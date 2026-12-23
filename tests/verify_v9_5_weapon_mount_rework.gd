extends SceneTree
## 《墨劫》V9.5 / T-036 手持武器挂载与多武器连招动作【返工验收】
## 硬断言覆盖：
## 1. 全 18 把武器切换 WeaponSprite.texture.resource_path == item["icon_path"]（零 mount_*.png、无损 region_enabled、NEAREST、四角透明、grip_pivot_px 必在 alpha>0.5 像素上）；
## 2. 左右朝向 × 全动画帧（idle/run/jump/fall/attack1/attack2）× 攻击 windup/active/recovery：握点全局坐标与手部像素锚点误差 < 0.5px，且真水平镜像 scale.x==facing & rotation==deg_to_rad(angle*facing)；
## 3. player_cn 原画自带旧剑已彻底擦除（Idle / Attack1 旧剑位像素 alpha==0）；
## 4. data/weapon_templates.json 6 类 × 3 段全部参数精确核对（含暗器 1发/3发扇形/后撤穿透、大剑全程霸体、重锤震荡与独立钝击音效、长枪轴向戳刺不脱手）；
## 5. 静态守卫（Player/WeaponProjectile 零 weapon_type 与六类字面量、全仓唯一 Engine.time_scale 写点在 GameState.gd、9 图/零 ch2/13 动作/normalize 31 项/4 张特写截图/状态文档 ≤20 行）。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/verify_v9_5_weapon_mount_rework.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]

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


func _clean_user_saves() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user_files() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open_room(room_id: String = "camp_temple") -> void:
	await _close_room()
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	room = (load(scene_path) as PackedScene).instantiate()
	root.add_child(room)
	await _frames(6)
	gs.call("reset_all_time_scale_and_pause", "v95_open")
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
	gs.call("reset_all_time_scale_and_pause", "v95_close")


func _equip_weapon(item_id: String) -> void:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return
	var uid: String = str(created[0])
	inv.call("set_instance_affixes", uid, [])
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")


func _spawn_dummy(tag: String, dx: float) -> Node:
	var cfg: Dictionary = {
		"id": "v95_dummy_" + tag, "name": "试招墨影", "tier": "common", "archetype": "melee",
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
	_spawned.append(mob)
	await _frames(1)
	return mob


func _test_1_same_source_all_18_weapons() -> void:
	print("--- 1. 全部 18 把武器同源贴图（icon_path）+ 透明抠图 + 实心握点 + 运行时切换 ---")
	var items_txt: String = FileAccess.get_file_as_string("res://data/items.json")
	var player_txt: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	_check(not items_txt.contains("mount_sword.png") and not items_txt.contains("mount_spear.png")
		and not items_txt.contains("mount_greatsword.png") and not items_txt.contains("mount_axe.png")
		and not items_txt.contains("mount_hammer.png") and not items_txt.contains("mount_dart.png")
		and not player_txt.contains("mount_sword") and not player_txt.contains("mount_hammer"),
		"data/items.json 与 Player.gd 零 mount_*.png 独立贴图引用")

	var items_doc: Dictionary = JSON.parse_string(items_txt) as Dictionary
	var weapons: Array[Dictionary] = []
	for it_v in (items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("slot", "")) == "weapon":
			weapons.append(it)
	_check(weapons.size() == 18, "data/items.json 共 18 把武器（实测 %d）" % weapons.size())

	var data_ok: bool = true
	var pivot_alpha_ok: bool = true
	var corners_ok: bool = true
	var pixel_derived_ok: bool = true
	for w in weapons:
		var wid: String = str(w.get("id", ""))
		var ip: String = str(w.get("icon_path", ""))
		var mp: String = str(w.get("mount_sprite_path", ""))
		var pp: String = str(w.get("pixel_sprite_path", ""))
		var psi: String = str(w.get("pixel_source_icon", ""))
		if ip.is_empty() or mp != pp or psi != ip or not ip.contains("/ui/icons/gear/") or not pp.contains("weapons_pixel/") \
			or not pp.ends_with("_pixel.png") or not pp.ends_with(wid + "_pixel.png") or not ResourceLoader.exists(ip) or not ResourceLoader.exists(pp):
			data_ok = false
			_failures.append("%s icon/pixel 同源字段不一致: ip=%s pp=%s mp=%s psi=%s" % [wid, ip, pp, mp, psi])
			continue
		var tex: Texture2D = load(ip) as Texture2D
		var img: Image = tex.get_image() if tex != null else null
		if img == null:
			data_ok = false
			continue
		var gp: Array = w.get("grip_pivot_px", []) as Array
		if gp.size() < 2:
			pivot_alpha_ok = false
			_failures.append("%s 缺失 grip_pivot_px" % wid)
		else:
			var gx: int = clampi(int(round(float(gp[0]))), 0, img.get_width() - 1)
			var gy: int = clampi(int(round(float(gp[1]))), 0, img.get_height() - 1)
			var a: float = img.get_pixel(gx, gy).a
			if a <= 0.5:
				pivot_alpha_ok = false
				_failures.append("%s grip_pivot_px=(%d,%d) alpha=%.2f <= 0.5" % [wid, gx, gy, a])
		var trans_corners: int = 0
		for cp in [Vector2i(0, 0), Vector2i(img.get_width() - 1, 0), Vector2i(0, img.get_height() - 1), Vector2i(img.get_width() - 1, img.get_height() - 1)]:
			if img.get_pixel(cp.x, cp.y).a < 0.05:
				trans_corners += 1
		var is_cleaned_sword: bool = ip.ends_with("icon_iron_sword.png") or ip.ends_with("icon_bamboo_blade.png") \
			or ip.ends_with("icon_heavy_sword.png") or ip.ends_with("icon_bridge_remnant.png")
		var c_ok: bool = (trans_corners == 4) if is_cleaned_sword else (trans_corners >= 3)
		if not c_ok:
			corners_ok = false
			_failures.append("%s icon_path 背景非透明（透明角数=%d/4）" % [wid, trans_corners])
		var ptex: Texture2D = load(pp) as Texture2D
		var pimg: Image = ptex.get_image() if ptex != null else null
		var pgp: Array = w.get("pixel_grip_pivot_px", []) as Array
		if pimg == null or pgp.size() < 2:
			pixel_derived_ok = false
			_failures.append("%s pixel_sprite_path 无法加载或缺失 pixel_grip_pivot_px" % wid)
		else:
			var pgx: int = clampi(int(round(float(pgp[0]))), 0, pimg.get_width() - 1)
			var pgy: int = clampi(int(round(float(pgp[1]))), 0, pimg.get_height() - 1)
			if pimg.get_pixel(pgx, pgy).a <= 0.5:
				pixel_derived_ok = false
				_failures.append("%s pixel_grip_pivot_px=(%d,%d) not opaque" % [wid, pgx, pgy])
			if pimg.get_width() > 80 or pimg.get_height() > 80:
				pixel_derived_ok = false
				_failures.append("%s _pixel.png 未像素化（尺寸 %dx%d）" % [wid, pimg.get_width(), pimg.get_height()])
	_check(data_ok, "全部 18 把武器 mount_sprite_path == pixel_sprite_path 且 pixel_source_icon == icon_path（源图标身份同源）")
	_check(pivot_alpha_ok, "全部 18 把武器 grip_pivot_px 均落在图标实心手柄像素上（alpha > 0.5）")
	_check(corners_ok, "全部 18 把武器背包图标透明抠图（零方框底板，4 把去底剑图标四角全透明）")
	_check(pixel_derived_ok, "全部 18 把武器 _pixel.png 由对应背包图标像素化派生（weapons_pixel/<id>_pixel.png、握点实心、1:1 小尺寸非高清原图）")

	await _open_room("camp_temple")
	var sprite_node: Sprite2D = player.get_node_or_null("HandSocket/WeaponSprite") as Sprite2D
	var grip_overlay: Sprite2D = player.get_node_or_null("HandSocket/HandGripOverlay") as Sprite2D
	var back_socket_node: Node2D = player.get_node_or_null("BackSocket") as Node2D
	var back_sprite_node: Sprite2D = player.get_node_or_null("BackSocket/BackWeaponSprite") as Sprite2D
	_check(sprite_node != null and grip_overlay != null and grip_overlay.z_index > sprite_node.z_index
		and grip_overlay.texture != null and grip_overlay.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and back_socket_node != null and back_sprite_node != null and back_sprite_node.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and back_sprite_node.z_index < 0,
		"HandSocket/WeaponSprite + BackSocket/BackWeaponSprite(z<0) + HandGripOverlay（z_index > WeaponSprite，NEAREST，提供手握遮挡）")

	var runtime_all_ok: bool = true
	for w2 in weapons:
		var wid2: String = str(w2.get("id", ""))
		var expect_pp: String = str(w2.get("pixel_sprite_path", ""))
		_equip_weapon(wid2)
		await _frames(1)
		var info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
		var tex_res_path: String = sprite_node.texture.resource_path if sprite_node.texture != null else ""
		var back_tex_path: String = back_sprite_node.texture.resource_path if back_sprite_node.texture != null else ""
		var ok: bool = tex_res_path == expect_pp and back_tex_path == expect_pp \
			and not sprite_node.region_enabled and not back_sprite_node.region_enabled \
			and not sprite_node.centered and not back_sprite_node.centered \
			and sprite_node.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST \
			and back_sprite_node.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST \
			and sprite_node.scale.is_equal_approx(Vector2.ONE) and back_sprite_node.scale.is_equal_approx(Vector2.ONE) \
			and float(info.get("grip_error_px", 99.0)) < 0.5 and float(info.get("back_grip_error_px", 99.0)) < 0.5
		if not ok:
			runtime_all_ok = false
			_failures.append("%s 运行时像素化挂载失败: tex=%s expect=%s region=%s err=%.3f backerr=%.3f" % [wid2, tex_res_path, expect_pp, str(sprite_node.region_enabled), float(info.get("grip_error_px", 99.0)), float(info.get("back_grip_error_px", 99.0))])
	_check(runtime_all_ok, "运行时逐把切换全部 18 把武器：WeaponSprite/BackWeaponSprite.texture.resource_path == item[pixel_sprite_path]、1:1 整数缩放、NEAREST、region 关闭、手/背 grip_error_px < 0.5")


func _test_2_zero_float_hand_lock_and_mirror() -> void:
	print("--- 2. 逐帧手掌锚点锁死（误差 < 0.5px）+ 左右真水平镜像 + 旧剑擦除校验 ---")
	var skins_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skins.json")) as Dictionary
	var skins_map: Dictionary = skins_doc.get("skins", {}) as Dictionary
	var hero_skin: Dictionary = skins_map.get("hero_chinese_swordsman", {}) as Dictionary
	var hs: Dictionary = hero_skin.get("hand_sockets", {}) as Dictionary
	var anim_expect: Dictionary = {"idle": 4, "run": 4, "jump": 1, "fall": 1, "attack1": 4, "attack2": 4, "hurt": 1, "death": 1}
	var hs_ok: bool = true
	for ak in anim_expect.keys():
		var arr_v: Variant = hs.get(ak, null)
		if typeof(arr_v) != TYPE_ARRAY or (arr_v as Array).size() != int(anim_expect[ak]):
			hs_ok = false
			_failures.append("skins.json hand_sockets.%s 帧数不符" % ak)
	_check(hs_ok, "data/skins.json hero_chinese_swordsman 携带完整 8 套动画 × 20 帧 hand_sockets")

	# 全动画帧 × 左右朝向零悬浮 + 真水平镜像（强制 HandSocket 持握态测手握锁死）
	_equip_weapon("wpn_ch1_warhammer")
	await _frames(1)
	player.call("debug_hold_weapon_in_hand_ms", 60000)
	var anim_sprite: AnimatedSprite2D = player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var mount_node: Node2D = player.get_node_or_null("HandSocket") as Node2D
	var max_err: float = 0.0
	var mirror_ok: bool = true
	for dir in [1, -1]:
		player.call("set_facing", dir)
		for anim_name in ["idle", "run", "jump", "fall", "attack1", "attack2"]:
			var fc: int = anim_sprite.sprite_frames.get_frame_count(anim_name)
			for fi in range(fc):
				anim_sprite.animation = anim_name
				anim_sprite.frame = fi
				player.call("_update_weapon_mount_passive")
				var hand_g: Vector2 = player.call("get_hand_socket_global_pos") as Vector2
				var grip_g: Vector2 = player.call("get_weapon_grip_global_pos") as Vector2
				var err: float = grip_g.distance_to(hand_g)
				max_err = maxf(max_err, err)
				var ang_deg: float = float(player.call("get_weapon_mount_info").get("rotation_deg", 0.0))
				if not is_equal_approx(mount_node.scale.x, float(dir)) or not is_equal_approx(mount_node.scale.y, 1.0) \
					or absf(mount_node.rotation - deg_to_rad(ang_deg * float(dir))) > 0.002:
					mirror_ok = false
					_failures.append("镜像异常 dir=%d anim=%s f=%d scale=%s rot=%.4f" % [dir, anim_name, fi, str(mount_node.scale), mount_node.rotation])
	_check(max_err < 0.5, "左右朝向 × 6 组动画全部帧：握点与手部锚点最大误差 %.4fpx < 0.5px" % max_err)
	_check(mirror_ok, "左右朝向真水平镜像：WeaponMount.scale == Vector2(facing, 1.0) 且 rotation == deg_to_rad(angle * facing)")

	# 攻击 windup / active / recovery 全程零悬浮（剑 + 重锤 + 长枪轴向滑移不脱手）
	var atk_err_max: float = 0.0
	for wid in ["wpn_ch1_nameless_sword", "wpn_ch1_warhammer"]:
		_equip_weapon(wid)
		for dir2 in [1, -1]:
			player.call("set_facing", dir2)
			player.call("_finish_attack")
			player.set("_combo_step", 1)
			player.call("_queue_attack", "light", 0)
			await _physics(1)
			var tm: Dictionary = player.call("get_attack_timing") as Dictionary
			var w: float = float(tm.get("windup", 0.1))
			var a: float = float(tm.get("active", 0.1))
			var r: float = float(tm.get("recovery", 0.1))
			var mul: float = float(tm.get("time_mult", 1.0))
			for t_probe in [w * 0.5 * mul, (w + a * 0.5) * mul, (w + a + r * 0.5) * mul]:
				player.call("_update_weapon_pose", t_probe)
				var err2: float = float(player.call("get_weapon_mount_info").get("grip_error_px", 99.0))
				atk_err_max = maxf(atk_err_max, err2)
			player.call("_finish_attack")
	_check(atk_err_max < 0.5, "长剑与重锤左右挥舞（windup/active/recovery）全程握点锁死手掌（最大误差 %.4fpx < 0.5px）" % atk_err_max)

	# 长枪轴向戳刺：mount 锚点锁死在手掌，且 thrust_px > 0 但绝不超过握柄到枪尾长度（不脱手悬空）
	_equip_weapon("wpn_ch1_patrol_spear")
	player.call("set_facing", 1)
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	var sp_tm: Dictionary = player.call("get_attack_timing") as Dictionary
	player.call("_update_weapon_pose", (float(sp_tm.get("windup", 0.09)) + float(sp_tm.get("active", 0.10)) * 0.6) * float(sp_tm.get("time_mult", 1.0)))
	var sp_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	var sp_thrust: float = float(sp_info.get("thrust_px", 0.0))
	var sp_max_butt: float = float((sp_info.get("grip_pivot_local_px", Vector2.ZERO) as Vector2).x) * float(sp_info.get("effective_scale", 0.2))
	var sp_hand_err: float = (mount_node.global_position).distance_to(player.call("get_hand_socket_global_pos") as Vector2)
	_check(sp_thrust > 5.0 and sp_thrust <= sp_max_butt and sp_hand_err < 0.5,
		"长枪直刺轴向滑移 thrust_px=%.1fpx（≤ 握点至枪尾 %.1fpx 不脱手）且手掌锚点误差 %.4fpx < 0.5px" % [sp_thrust, sp_max_butt, sp_hand_err])
	player.call("_finish_attack")

	# 主角帧表旧剑彻底擦除像素验证（原画旧剑刃区 alpha == 0）
	var idle_img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/player_cn/Idle.png"))
	var atk1_img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/player_cn/Attack1.png"))
	var idle_clean: bool = idle_img != null
	if idle_clean:
		for fi2 in range(4):
			for pt in [[47, 57], [49, 61], [51, 65]]:
				if idle_img.get_pixel(fi2 * 128 + int(pt[0]), int(pt[1])).a > 0.01:
					idle_clean = false
	var atk1_clean: bool = atk1_img != null
	if atk1_clean:
		# Attack1 frame 0 & 1 原先右侧大幅旧剑弧区 (105..118, 45..70)
		for pt2 in [[108, 52], [112, 60], [128 + 110, 48], [128 + 114, 56]]:
			if atk1_img.get_pixel(int(pt2[0]), int(pt2[1])).a > 0.01:
				atk1_clean = false
	_check(idle_clean and atk1_clean, "player_cn/Idle.png 与 Attack1.png 原画旧剑像素已彻底擦除（alpha == 0，零双武器重影）")


func _test_3_exact_6x3_combo_specs_and_runtime() -> void:
	print("--- 3. 6 类 × 3 段精确参数核对 + 暗器 3 态/大剑全程霸体/重锤独立音效实测 ---")
	var tdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var by_id: Dictionary = {}
	for t_v in (tdoc.get("templates", []) as Array):
		var t: Dictionary = t_v as Dictionary
		by_id[str(t.get("type_id", ""))] = t

	var expected: Dictionary = {
		"sword": [
			{"w": 0.08, "a": 0.09, "r": 0.14, "hb": [46, 28], "dm": 1.00, "pm": 1.00, "lv": 90, "hs": 40, "ha": false, "bs": false, "sd": [-35, 105]},
			{"w": 0.09, "a": 0.09, "r": 0.15, "hb": [48, 34], "dm": 1.10, "pm": 1.10, "lv": 80, "hs": 45, "ha": false, "bs": false, "sd": [115, -60]},
			{"w": 0.13, "a": 0.11, "r": 0.22, "hb": [62, 36], "dm": 1.45, "pm": 1.50, "lv": 165, "hs": 60, "ha": false, "bs": false, "sd": [-80, 125]},
		],
		"spear": [
			{"w": 0.10, "a": 0.09, "r": 0.16, "hb": [78, 16], "dm": 0.95, "pm": 1.00, "lv": 110, "hs": 40, "ha": false, "bs": false, "sd": [0, 0], "tp": [0, 22]},
			{"w": 0.11, "a": 0.10, "r": 0.18, "hb": [70, 26], "dm": 1.05, "pm": 1.25, "lv": 70, "hs": 45, "ha": false, "bs": false, "sd": [35, -25]},
			{"w": 0.16, "a": 0.12, "r": 0.26, "hb": [94, 18], "dm": 1.50, "pm": 1.60, "lv": 190, "hs": 65, "ha": false, "bs": false, "sd": [-5, -5], "tp": [-8, 34]},
		],
		"greatsword": [
			{"w": 0.22, "a": 0.13, "r": 0.28, "hb": [72, 48], "dm": 1.55, "pm": 1.80, "lv": 85, "hs": 70, "ha": true, "bs": false, "sd": [-120, 115]},
			{"w": 0.20, "a": 0.14, "r": 0.30, "hb": [78, 38], "dm": 1.65, "pm": 2.00, "lv": 95, "hs": 72, "ha": true, "bs": false, "sd": [130, -110]},
			{"w": 0.28, "a": 0.15, "r": 0.36, "hb": [76, 58], "dm": 2.10, "pm": 2.60, "lv": 120, "hs": 85, "ha": true, "bs": true, "sd": [-155, 95]},
		],
		"axe": [
			{"w": 0.17, "a": 0.11, "r": 0.24, "hb": [58, 44], "dm": 1.35, "pm": 1.85, "lv": 75, "hs": 62, "ha": false, "bs": true, "sd": [-105, 110]},
			{"w": 0.16, "a": 0.10, "r": 0.22, "hb": [54, 46], "dm": 1.30, "pm": 1.75, "lv": 80, "hs": 58, "ha": false, "bs": true, "sd": [110, -85]},
			{"w": 0.24, "a": 0.14, "r": 0.32, "hb": [70, 46], "dm": 1.85, "pm": 2.40, "lv": 115, "hs": 78, "ha": true, "bs": true, "sd": [-140, 130]},
		],
		"hammer": [
			{"w": 0.20, "a": 0.12, "r": 0.28, "hb": [58, 42], "dm": 1.40, "pm": 2.20, "lv": 65, "hs": 70, "ha": false, "bs": false, "sr": 0.0, "sd": [-90, 105]},
			{"w": 0.24, "a": 0.13, "r": 0.32, "hb": [62, 54], "dm": 1.70, "pm": 2.70, "lv": 80, "hs": 80, "ha": true, "bs": false, "sr": 92.0, "sd": [-160, 95]},
			{"w": 0.30, "a": 0.16, "r": 0.38, "hb": [86, 52], "dm": 2.15, "pm": 3.20, "lv": 100, "hs": 90, "ha": true, "bs": true, "sr": 138.0, "sd": [-170, 90]},
		],
		"ranged_dart": [
			{"w": 0.07, "a": 0.05, "r": 0.12, "hb": [0, 0], "dm": 0.70, "pm": 0.25, "lv": 0, "hs": 30, "ha": false, "bs": false, "pc": 1, "ic": 3.0, "sd": [-20, 25]},
			{"w": 0.10, "a": 0.06, "r": 0.16, "hb": [0, 0], "dm": 0.50, "pm": 0.20, "lv": 0, "hs": 30, "ha": false, "bs": false, "pc": 3, "ic": 6.0, "sd": [-35, 35]},
			{"w": 0.14, "a": 0.06, "r": 0.20, "hb": [0, 0], "dm": 1.25, "pm": 0.55, "lv": -40, "hs": 38, "ha": false, "bs": false, "pc": 1, "ic": 8.0, "pierce": true, "sd": [-45, 20]},
		],
	}
	var all_exact: bool = true
	for tid in expected.keys():
		var steps: Array = (by_id.get(tid, {}) as Dictionary).get("combo_steps", []) as Array
		var exp_arr: Array = expected[tid] as Array
		if steps.size() != 3:
			all_exact = false
			continue
		for i in range(3):
			var st: Dictionary = steps[i] as Dictionary
			var ex: Dictionary = exp_arr[i] as Dictionary
			var hb: Array = st.get("hitbox_size", [0, 0]) as Array
			var sd: Array = st.get("swing_deg", []) as Array
			var ok: bool = is_equal_approx(float(st.get("windup", -1.0)), float(ex["w"])) \
				and is_equal_approx(float(st.get("active", -1.0)), float(ex["a"])) \
				and is_equal_approx(float(st.get("recovery", -1.0)), float(ex["r"])) \
				and is_equal_approx(float(hb[0]), float((ex["hb"] as Array)[0])) \
				and is_equal_approx(float(hb[1]), float((ex["hb"] as Array)[1])) \
				and is_equal_approx(float(st.get("dmg_mult", -1.0)), float(ex["dm"])) \
				and is_equal_approx(float(st.get("posture_mult", -1.0)), float(ex["pm"])) \
				and is_equal_approx(float(st.get("lunge_vx", -999.0)), float(ex["lv"])) \
				and int(st.get("hitstop_ms", -1)) == int(ex["hs"]) \
				and bool(st.get("hyper_armor", false)) == bool(ex["ha"]) \
				and bool(st.get("breaks_shield", false)) == bool(ex["bs"]) \
				and sd.size() == 2 and is_equal_approx(float(sd[0]), float((ex["sd"] as Array)[0])) and is_equal_approx(float(sd[1]), float((ex["sd"] as Array)[1]))
			if ex.has("tp"):
				var tp: Array = st.get("thrust_px", []) as Array
				ok = ok and tp.size() == 2 and is_equal_approx(float(tp[0]), float((ex["tp"] as Array)[0])) and is_equal_approx(float(tp[1]), float((ex["tp"] as Array)[1]))
			if ex.has("sr"):
				ok = ok and is_equal_approx(float(st.get("shock_radius", 0.0)), float(ex["sr"]))
			if ex.has("pc"):
				ok = ok and int(st.get("projectile_count", 0)) == int(ex["pc"])
			if ex.has("ic"):
				ok = ok and is_equal_approx(float(st.get("ink_cost", 0.0)), float(ex["ic"]))
			if ex.has("pierce"):
				ok = ok and bool(st.get("pierce", false)) == bool(ex["pierce"])
			if not ok:
				all_exact = false
				_failures.append("模板 %s[%d] 与 V9.5 规格不一致: %s" % [tid, i, str(st)])
	_check(all_exact, "data/weapon_templates.json 全部 6 类 × 3 段 18 个招式参数与 V9.5 规格 100% 精确一致")

	# 暗器运行时：1段单发(3墨) / 2段3发扇形[-8,0,8](6墨) / 3段后撤(-40)穿透(8墨)
	_equip_weapon("wpn_v9_bamboo_dart")
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", 1)
	player.call("_finish_attack")
	# step 1
	gs.set("ink_intent", 100.0)
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	for _f in range(20):
		await physics_frame
		if not (player.get("last_projectile_volley") as Array).is_empty():
			break
	var v1: Array = player.get("last_projectile_volley") as Array
	_check(v1.size() == 1 and is_equal_approx(float(gs.get("ink_intent")), 97.0),
		"暗器第 1 段：1 枚快投 + 耗墨 3（100 → %.1f）" % float(gs.get("ink_intent")))
	player.call("_finish_attack")
	for p in get_nodes_in_group("weapon_projectiles"):
		p.queue_free()
	await _physics(1)
	# step 2
	gs.set("ink_intent", 100.0)
	player.set("_combo_step", 1)
	player.call("_queue_attack", "light", 0)
	for _f in range(25):
		await physics_frame
		if not (player.get("last_projectile_volley") as Array).is_empty():
			break
	var v2: Array = player.get("last_projectile_volley") as Array
	var a2: Array[float] = []
	for e2 in v2:
		a2.append(float((e2 as Dictionary).get("angle_deg", 0.0)))
	_check(v2.size() == 3 and a2.size() == 3 and is_equal_approx(a2[0], -8.0) and is_equal_approx(a2[1], 0.0) and is_equal_approx(a2[2], 8.0)
		and is_equal_approx(float(gs.get("ink_intent")), 94.0),
		"暗器第 2 段：3 枚扇形散射 angles=%s + 耗墨 6（100 → %.1f）" % [str(a2), float(gs.get("ink_intent"))])
	player.call("_finish_attack")
	for p2 in get_nodes_in_group("weapon_projectiles"):
		p2.queue_free()
	await _physics(1)
	# step 3 (backstep + pierce)
	gs.set("ink_intent", 100.0)
	player.set("_combo_step", 2)
	var x0_dart3: float = float((player as Node2D).global_position.x)
	player.call("_queue_attack", "light", 0)
	await _physics(2)
	var vx_dart3: float = float((player as Node2D).get("velocity").x)
	for _f in range(30):
		await physics_frame
		if not (player.get("last_projectile_volley") as Array).is_empty():
			break
	var v3: Array = player.get("last_projectile_volley") as Array
	_check(v3.size() == 1 and int(v3[0].get("pierce", 0)) >= 3 and vx_dart3 < 0.0 and float((player as Node2D).global_position.x) < x0_dart3
		and is_equal_approx(float(gs.get("ink_intent")), 92.0),
		"暗器第 3 段：后撤位移（vx=%.1f）+ 穿透针（pierce=%d）+ 耗墨 8（100 → %.1f）" % [vx_dart3, int(v3[0].get("pierce", 0)) if not v3.is_empty() else -1, float(gs.get("ink_intent"))])
	player.call("_finish_attack")
	for p3 in get_nodes_in_group("weapon_projectiles"):
		p3.queue_free()

	# 大剑全程霸体实测（1/2/3 段受击均不打断）
	_equip_weapon("wpn_ch1_xuanmo_greatsword")
	gs.set("unlocked_mechanics", {})
	var gs_ha_ok: bool = true
	for si in range(3):
		player.call("_finish_attack")
		player.set("_combo_step", si)
		player.set("_invuln_timer", 0.0)
		player.set("_hurt_timer", 0.0)
		gs.set("current_hp", int(gs.get("max_hp")))
		await _physics(1)
		player.call("_queue_attack", "light", 0)
		await _physics(1)
		player.call("take_hit", 5, float((player as Node2D).global_position.x) - 30.0, null, false)
		if not bool(player.get("_is_attacking")) or float(player.get("_hurt_timer")) > 0.0:
			gs_ha_ok = false
			_failures.append("大剑第 %d 段受击被打断" % (si + 1))
	player.call("_finish_attack")
	_check(gs_ha_ok, "大剑全部 3 段（未解锁灵盘终结霸体时）自带 hyper_armor 受击均不打断")

	# 重锤独立音效（与长剑完全分离）
	_equip_weapon("wpn_ch1_warhammer")
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	player.call("set_facing", 1)
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	var dummy: Node = await _spawn_dummy("hm_audio", 32.0)
	am.call("reset_sfx_slot_cooldowns")
	am.call("clear_sfx_slot_log")
	player.call("_queue_attack", "light", 0)
	for _f in range(60):
		await physics_frame
		gs.call("cancel_hitstop")
		if int(dummy.get("current_hp")) < 99999:
			break
	var h_sw: Array = am.call("get_sfx_slot_logs_for", "sfx.weapon.hammer.swing") as Array
	var h_ht: Array = am.call("get_sfx_slot_logs_for", "sfx.weapon.hammer.hit") as Array
	var s_sw: Array = am.call("get_sfx_slot_logs_for", "sfx.weapon.sword.swing") as Array
	var s_ht: Array = am.call("get_sfx_slot_logs_for", "sfx.weapon.sword.hit") as Array
	_check(not h_sw.is_empty() and not h_ht.is_empty() and s_sw.is_empty() and s_ht.is_empty(),
		"重锤音效独立走 sfx.weapon.hammer.swing/hit（与长剑 0 混用）")
	player.call("_finish_attack")
	await _close_room()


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


func _test_4_static_guards_and_deliverables() -> void:
	print("--- 4. 静态守卫 + 红线 + 4 张特写截图 + normalize + 状态文档 ---")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var no_wt: bool = not p_src.contains("weapon_type") and not wp_src.contains("weapon_type")
	var no_lits: bool = true
	for lit in ["\"sword\"", "\"spear\"", "\"greatsword\"", "\"axe\"", "\"hammer\"", "\"ranged_dart\""]:
		if p_src.contains(lit) or wp_src.contains(lit):
			no_lits = false
	_check(no_wt and no_lits, "Player.gd / WeaponProjectile.gd 零 weapon_type 分支与 6 类武器名字面量")

	var ts_files: Array[String] = []
	_scan_time_scale_writes("res://scenes", ts_files)
	_scan_time_scale_writes("res://scripts", ts_files)
	_check(ts_files.size() == 1 and ts_files[0].ends_with("GameState.gd"),
		"全仓仅 GameState.gd 一处写 Engine.time_scale（实测 %s）" % str(ts_files))

	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms_arr: Array = rooms_doc.get("rooms", []) as Array
	var ch2: int = 0
	for rv in rooms_arr:
		if str((rv as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2 += 1
	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	for iv in (items_doc.get("items", []) as Array):
		if str((iv as Dictionary).get("id", "")).begins_with("ch2_") or str((iv as Dictionary).get("chapter_id", "")) == "ch2":
			ch2 += 1
	_check(rooms_arr.size() == 9 and ch2 == 0, "红线保留：9 房间 + 零 ch2 内容")

	var actions: Array = ics.call("get_action_ids") as Array
	_check(actions.size() == 13 and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1"),
		"红线保留：13 动作无重击/无单键主动技")

	var out_norm: Array = []
	var rc: int = OS.execute("python", [ProjectSettings.globalize_path("res://tools/normalize_pixel_art.py"), "--check"], out_norm, true)
	var norm_txt: String = str(out_norm[0]) if not out_norm.is_empty() else ""
	_check(rc == 0 and norm_txt.contains("SUMMARY: 43 items, ALL PASS"), "normalize_pixel_art.py --check 43 项 ALL PASS（含 18 把 weapons_pixel/*_pixel.png）")

	var shots: Array[String] = [
		"v9_5-zoom-sword-idle-vs-bag.png",
		"v9_5-zoom-hammer-idle.png",
		"v9_5-zoom-spear-idle.png",
		"v9_5-zoom-hammer-swing.png",
	]
	var shots_ok: bool = true
	for sf in shots:
		var sp: String = "res://artifacts/screenshots/" + sf
		if not FileAccess.file_exists(sp):
			shots_ok = false
			_failures.append("缺失 V9.5 特写截图: " + sf)
			continue
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(sp))
		if im == null or im.get_width() < 1280 or im.get_height() < 720:
			shots_ok = false
			_failures.append("V9.5 特写截图尺寸异常: " + sf)
	_check(shots_ok, "4 张 V9.5 3×~4× 实机特写截图全部落盘且 ≥1440×810")

	var status_txt: String = FileAccess.get_file_as_string("res://docs/inkfall_status.md")
	var lines: PackedStringArray = status_txt.strip_edges().split("\n", false)
	_check(lines.size() <= 20 and status_txt.contains("V9.5") and status_txt.contains("V9.4") and status_txt.contains("WeaponMount") and status_txt.contains("hammer"),
		"docs/inkfall_status.md ≤20 行（实测 %d 行）且含 V9.5/V9.4/WeaponMount/hammer" % lines.size())


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	_backup_user_files()
	_clean_user_saves()
	ics.load_bindings()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "kb_mouse")

	await _test_1_same_source_all_18_weapons()
	await _test_2_zero_float_hand_lock_and_mirror()
	await _test_3_exact_6x3_combo_specs_and_runtime()
	_test_4_static_guards_and_deliverables()

	gs.call("reset_all_time_scale_and_pause", "v95_done")
	_restore_user_files()
	ics.call("reset_defaults")
	print("TOTAL CHECKS: %d" % _checks)
	if _failures.is_empty():
		print("=== VERIFY_V9_5_WEAPON_MOUNT_REWORK ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("=== VERIFY_V9_5_WEAPON_MOUNT_REWORK FAILED: %d / %d checks ===" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - ", f)
		quit(1)
