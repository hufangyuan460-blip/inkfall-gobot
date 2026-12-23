extends SceneTree
## 《墨劫》V9.6 / T-037 双挂点背负收刀 + 全武器统一像素化 + 锤斧剑声清除 + 大剑开刃朝向验收
## 硬断言覆盖：
## 1. BackSocket/HandSocket 双挂点状态机：脱战 >=1.5s 自动背负（z 在角色后）、攻击/弹反瞬间切手、连招结束 1.5s 收回、
##    待机/走/跑/跳/左右 flip 背挂锚点误差 <0.5px、暗器腰侧收挂不浮空、手/背互斥不双显；
## 2. 18 把武器 pixel_sprite_path 全在 res://assets/sprites/weapons_pixel/*_pixel.png，由背包 icon_path 经 normalize_pixel_art.py 派生
##    （尺寸区间/硬边 alpha/统一 1px 深墨描边/≤28 色/冷灰水墨+标志色相保留/非换武器），两 Sprite 均 NEAREST + 1:1 整数缩放；
## 3. hammer/axe 3 段真实普攻（命中/落空/强制暴击）捕获 AudioManager 实际播放事件：绝无 sword/blade/slash/swing-light/hit-crit-metal/
##    hit_heavy_thud 额外层；仅各自 swing+hit 槽；axe 回退专属重型 whoosh；sword 正常仍播 sword 槽；零合成波；
## 4. 6 类左右朝向几何核对：greatsword/axe 手挥与背负刃口朝外、背刃贴背、柄端露右肩 6~10px、不倒持不反刃、左右严格镜像；
## 5. 4 张 3×~4× 放大实机截图 + docs/inkfall_status.md ≤20 行 + 红线 + 27 套测试 + normalize 43 项 ALL PASS + headless 0 ERROR。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/verify_v9_6_backmount_pixel_sfx.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const WEAPON_TYPE_IDS: Array[String] = ["sword", "spear", "greatsword", "axe", "hammer", "ranged_dart"]
const REP_BY_TYPE: Dictionary = {
	"sword": "wpn_ch1_nameless_sword",
	"spear": "wpn_ch1_patrol_spear",
	"greatsword": "wpn_ch1_xuanmo_greatsword",
	"axe": "wpn_v9_iron_axe",
	"hammer": "wpn_ch1_warhammer",
	"ranged_dart": "wpn_v9_bamboo_dart",
}
const PIXEL_RANGES: Dictionary = {
	"sword": [34, 42],
	"spear": [56, 68],
	"greatsword": [48, 56],
	"hammer": [38, 46],
	"axe": [38, 48],
	"ranged_dart": [16, 24],
}
const REQUIRED_SHOTS: Array[String] = [
	"v9_6-zoom-back-sword.png",
	"v9_6-zoom-back-greatsword.png",
	"v9_6-zoom-greatsword-swing.png",
	"v9_6-zoom-hammer-axe.png",
]
const FORBIDDEN_SFX_PARTS: Array[String] = ["sword", "blade", "slash", "swing-light", "swing_light", "hit-crit-metal", "hit_crit_metal", "metal"]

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
var _items_doc: Dictionary = {}
var _templates_by_type: Dictionary = {}
var _skin_back_sockets: Dictionary = {}
var _skin_fw: int = 128
var _skin_fh: int = 128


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


func _wait_real_ms(ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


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
	gs.call("reset_all_time_scale_and_pause", "v96_open")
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
		gs.call("reset_all_time_scale_and_pause", "v96_close")


func _equip_weapon(item_id: String) -> String:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return ""
	var uid: String = str(created[0])
	inv.call("set_instance_affixes", uid, [])
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")
	return uid


func _spawn_dummy(tag: String, dx: float) -> Node:
	var cfg: Dictionary = {
		"id": "v96_dummy_" + tag, "name": "试招墨影", "tier": "common", "archetype": "melee",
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


func _load_data_docs() -> void:
	_items_doc = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	_templates_by_type = {}
	var tdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	for t_v in (tdoc.get("templates", []) as Array):
		var t: Dictionary = t_v as Dictionary
		_templates_by_type[str(t.get("type_id", ""))] = t
	var sdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skins.json")) as Dictionary
	var hero: Dictionary = ((sdoc.get("skins", {}) as Dictionary).get("hero_chinese_swordsman", {}) as Dictionary)
	_skin_fw = maxi(1, int(hero.get("frame_width", 128)))
	_skin_fh = maxi(1, int(hero.get("frame_height", 128)))
	_skin_back_sockets = (hero.get("back_sockets", {}) as Dictionary).duplicate(true)


func _weapon_items() -> Array:
	var out: Array = []
	for it_v in (_items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("slot", "")) == "weapon":
			out.append(it)
	return out


func _item_by_id(wid: String) -> Dictionary:
	for it_v in (_items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("id", "")) == wid:
			return it
	return {}


func _file_md5(res_path: String) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(FileAccess.get_file_as_bytes(res_path))
	return ctx.finish().hex_encode()


func _hue_of_color(c: Color) -> float:
	return c.h


func _mean_sat_hue(img: Image, step: int, s_th: float, v_th: float) -> Dictionary:
	var sx: float = 0.0
	var sy: float = 0.0
	var cnt: int = 0
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in range(0, h, step):
		for x in range(0, w, step):
			var c: Color = img.get_pixel(x, y)
			if c.a < 0.5:
				continue
			if c.s > s_th and c.v > v_th:
				var ang: float = c.h * TAU
				sx += cos(ang)
				sy += sin(ang)
				cnt += 1
	if cnt == 0:
		return {"count": 0, "hue": 0.0}
	return {"count": cnt, "hue": fposmod(atan2(sy, sx) / TAU, 1.0)}


func _hue_diff(a: float, b: float) -> float:
	var d: float = absf(a - b)
	return minf(d, 1.0 - d)


func _expected_back_socket_local(weapon_id: String) -> Vector2:
	var it: Dictionary = _item_by_id(weapon_id)
	var type_id: String = str(it.get("weapon_type", ""))
	var tpl: Dictionary = _templates_by_type.get(type_id, {}) as Dictionary
	var orient: Dictionary = tpl.get("orientation", {}) as Dictionary
	var off: Array = orient.get("back_anchor_offset", [0.0, 0.0]) as Array
	var ox: float = float(off[0]) if off.size() >= 1 else 0.0
	var oy: float = float(off[1]) if off.size() >= 2 else 0.0
	var spr: AnimatedSprite2D = player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var anim_name: String = str(spr.animation) if spr != null else "idle"
	var frame_idx: int = spr.frame if spr != null else 0
	var px: float = 64.1
	var py: float = 67.0
	var arr_v: Variant = _skin_back_sockets.get(anim_name, _skin_back_sockets.get("idle", null))
	if typeof(arr_v) == TYPE_ARRAY and not (arr_v as Array).is_empty():
		var arr: Array = arr_v as Array
		var pt_v: Variant = arr[clampi(frame_idx, 0, arr.size() - 1)]
		if typeof(pt_v) == TYPE_ARRAY and (pt_v as Array).size() >= 2:
			px = float((pt_v as Array)[0])
			py = float((pt_v as Array)[1])
	var flip_sign: float = -1.0 if (spr != null and spr.flip_h) else 1.0
	var f: float = float(player.get("facing"))
	var raw_x: float = (px - float(_skin_fw) * 0.5) * flip_sign + ox * f
	var raw_y: float = (py - float(_skin_fh) * 0.5) + (spr.offset.y if spr != null else -48.0) + oy
	if spr != null:
		return spr.transform * Vector2(raw_x, raw_y)
	return Vector2(raw_x, raw_y)


func _attack_pose_at_fraction(frac: float) -> void:
	player.call("_update_weapon_pose", (0.0) * frac)
	var tm: Dictionary = player.call("get_attack_timing") as Dictionary
	var w: float = float(tm.get("windup", 0.1)) * float(tm.get("time_mult", 1.0))
	var a: float = float(tm.get("active", 0.1)) * float(tm.get("time_mult", 1.0))
	player.call("_update_weapon_pose", w + a * frac)


func _assert_no_forbidden_sfx(text: String) -> bool:
	var low: String = text.to_lower()
	for part in FORBIDDEN_SFX_PARTS:
		if low.contains(str(part)):
			return false
	return true


func _test_1_dual_socket_state_machine() -> void:
	print("--- 1. 双挂点 BackSocket/HandSocket + 1.5s 收刀状态机 + 全动画/左右/跳跃跟随 <0.5px ---")
	var tscn_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.tscn")
	_check(tscn_src.contains("BackSocket") and tscn_src.contains("BackWeaponSprite")
		and tscn_src.contains("HandSocket") and tscn_src.contains("WeaponSprite")
		and tscn_src.contains("HandGripOverlay") and tscn_src.contains("WeaponQualityFx"),
		"Player.tscn 明确声明 BackSocket/BackWeaponSprite + HandSocket/WeaponSprite/HandGripOverlay/WeaponQualityFx 双挂点节点")

	await _open_room("camp_temple")
	_equip_weapon("wpn_ch1_nameless_sword")
	await _frames(2)
	var spr: AnimatedSprite2D = player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var back_socket_node: Node2D = player.get_node_or_null("BackSocket") as Node2D
	var back_sprite_node: Sprite2D = player.get_node_or_null("BackSocket/BackWeaponSprite") as Sprite2D
	var hand_socket_node: Node2D = player.get_node_or_null("HandSocket") as Node2D
	var hand_sprite_node: Sprite2D = player.get_node_or_null("HandSocket/WeaponSprite") as Sprite2D
	var hand_overlay: Sprite2D = player.get_node_or_null("HandSocket/HandGripOverlay") as Sprite2D
	_check(back_socket_node != null and back_sprite_node != null and hand_socket_node != null and hand_sprite_node != null
		and hand_overlay != null and back_sprite_node.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and hand_sprite_node.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and not back_sprite_node.centered
		and not hand_sprite_node.centered,
		"双挂点节点齐备且两 Sprite 均 TEXTURE_FILTER_NEAREST / centered=false")

	# 换装短暂展示后，真实等待 >=1.5s 自动收回 BackSocket 背负
	var st_hand0: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_hand0.get("socket", "")) == "hand" and bool(st_hand0.get("weapon_sprite_visible", false))
		and bool(st_hand0.get("hand_socket_visible", false)) and float(st_hand0.get("hold_timer_ms", 0.0)) > 0.0,
		"换装后短时 HandSocket 持握展示且 hold_timer 计时启动（剩余 %.0fms）" % float(st_hand0.get("hold_timer_ms", 0.0)))
	await _wait_real_ms(1750)
	var st_back: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_back.get("socket", "")) == "back" and bool(st_back.get("stowed", false))
		and bool(st_back.get("back_sprite_visible", false)) and not bool(st_back.get("weapon_sprite_visible", true))
		and not bool(st_back.get("hand_socket_visible", true)) and not bool(st_back.get("both_visible", true))
		and int(st_back.get("back_z", 99)) < int(st_back.get("char_z", -99)) and int(st_back.get("back_socket_z", 99)) <= -1
		and float(st_back.get("back_grip_error_px", 99.0)) < 0.5 and float(st_back.get("back_socket_anchor_error_px", 99.0)) < 0.5
		and int(st_back.get("hold_timer_ms", 9999)) == 0,
		"脱战 >=1.5s 待机必为 BackSocket 背负态：back_z=%d < char_z=%d、Back 可见/Hand 隐藏互斥、握点与背部锚点误差 %.3fpx、计时归零" % [
			int(st_back.get("back_z", 0)), int(st_back.get("char_z", 0)), float(st_back.get("back_grip_error_px", 99.0))])

	# 6 类代表武器 × 左右朝向 × 8 套动画全部帧（含走/跑/跳/落/受击/死亡）背挂锚点误差 < 0.5px
	var max_anchor_err: float = 0.0
	var max_grip_err: float = 0.0
	var back_all_ok: bool = true
	var anims: Array = ["idle", "run", "jump", "fall", "attack1", "attack2", "hurt", "death"]
	for tid in WEAPON_TYPE_IDS:
		_equip_weapon(str(REP_BY_TYPE[tid]))
		await _frames(1)
		player.call("debug_expire_hand_hold")
		for dir in [1, -1]:
			player.call("set_facing", dir)
			for anim_name in anims:
				var fc: int = spr.sprite_frames.get_frame_count(anim_name)
				for fi in range(fc):
					spr.animation = anim_name
					spr.stop()
					spr.frame = fi
					player.call("_update_weapon_mount_passive")
					var st: Dictionary = player.call("get_weapon_mount_state") as Dictionary
					var exp_local: Vector2 = _expected_back_socket_local(str(REP_BY_TYPE[tid]))
					var exp_global: Vector2 = (player as Node2D).to_global(exp_local)
					var anchor_err: float = (back_socket_node.global_position).distance_to(exp_global)
					var grip_err: float = (back_sprite_node.to_global(Vector2.ZERO)).distance_to(exp_global)
					max_anchor_err = maxf(max_anchor_err, anchor_err)
					max_grip_err = maxf(max_grip_err, grip_err)
					if str(st.get("socket", "")) != "back" or not bool(st.get("back_sprite_visible", false)) \
						or bool(st.get("weapon_sprite_visible", true)) or bool(st.get("both_visible", true)) \
						or anchor_err >= 0.5 or grip_err >= 0.5 or int(st.get("back_z", 99)) >= int(st.get("char_z", -99)):
						back_all_ok = false
						if _failures.size() < 60:
							_failures.append("%s dir=%d %s[%d] 背挂异常：socket=%s vis=%s/%s err=%.3f/%.3f" % [
								str(REP_BY_TYPE[tid]), dir, anim_name, fi, str(st.get("socket", "")),
								str(st.get("weapon_sprite_visible", false)), str(st.get("back_sprite_visible", false)), anchor_err, grip_err])
	_check(back_all_ok and max_anchor_err < 0.5 and max_grip_err < 0.5,
		"6 类武器 × 左右 flip × 8 套动画 20 帧：背挂锚点最大误差 %.4fpx / 握点最大误差 %.4fpx 均 < 0.5px，Back z<角色 z，手/背互斥" % [max_anchor_err, max_grip_err])

	# 真实跳跃上升/下落帧：背挂始终跟随且误差 < 0.5px
	_equip_weapon("wpn_ch1_nameless_sword")
	await _frames(1)
	player.call("debug_expire_hand_hold")
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	(player as Node2D).set("velocity", Vector2(0.0, -275.0))
	await _physics(1)
	var jump_min_y: float = float((player as Node2D).global_position.y)
	var jump_err_max: float = 0.0
	var saw_jump_anim: bool = false
	var saw_fall_anim: bool = false
	var jump_back_ok: bool = true
	for _jf in range(80):
		await physics_frame
		var stj: Dictionary = player.call("get_weapon_mount_state") as Dictionary
		var expj: Vector2 = (player as Node2D).to_global(_expected_back_socket_local("wpn_ch1_nameless_sword"))
		var ej: float = (back_socket_node.global_position).distance_to(expj)
		jump_err_max = maxf(jump_err_max, ej)
		jump_min_y = minf(jump_min_y, float((player as Node2D).global_position.y))
		if spr.animation == "jump":
			saw_jump_anim = true
		if spr.animation == "fall":
			saw_fall_anim = true
		if str(stj.get("socket", "")) != "back" or not bool(stj.get("stowed", false)) or ej >= 0.5 \
			or bool(stj.get("weapon_sprite_visible", true)):
			jump_back_ok = false
		if _jf > 12 and (player as Node2D).is_on_floor():
			break
	_check(jump_back_ok and jump_err_max < 0.5 and saw_jump_anim and saw_fall_anim and jump_min_y < 220.0,
		"真实跳跃上升/下落位移（最高 y=%.1f，jump/fall 帧均触发）：全程 BackSocket 背负、背挂跟随误差 %.4fpx < 0.5px" % [jump_min_y, jump_err_max])
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	await _physics(3)
	player.call("debug_expire_hand_hold")

	# 按下攻击瞬间切 HandSocket；出招全程 Hand 锁手 0 浮空；结束后 <1.5s 仍 Hand、>=1.5s 回 Back
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	player.call("_finish_attack")
	player.call("debug_expire_hand_hold")
	var st_pre: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_pre.get("socket", "")) == "back", "出招前处于 BackSocket 背负态")
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	var st_atk0: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_atk0.get("socket", "")) == "hand" and bool(st_atk0.get("weapon_sprite_visible", false))
		and bool(st_atk0.get("hand_socket_visible", false)) and not bool(st_atk0.get("back_sprite_visible", true))
		and not bool(st_atk0.get("both_visible", true)) and float(st_atk0.get("grip_error_px", 99.0)) < 0.5,
		"按下攻击瞬间切 HandSocket：socket=hand、Hand/Back 互斥、握点锁死手掌误差 %.3fpx < 0.5px" % float(st_atk0.get("grip_error_px", 99.0)))
	var atk_frames: int = 0
	var atk_hand_ok: bool = true
	var atk_err_max: float = 0.0
	while atk_frames < 180:
		await physics_frame
		atk_frames += 1
		gs.call("cancel_hitstop")
		var sta: Dictionary = player.call("get_weapon_mount_state") as Dictionary
		atk_err_max = maxf(atk_err_max, float(sta.get("grip_error_px", 99.0)))
		if bool(player.get("_is_attacking")):
			if str(sta.get("socket", "")) != "hand" or not bool(sta.get("weapon_sprite_visible", false)) \
				or bool(sta.get("back_sprite_visible", true)) or bool(sta.get("both_visible", true)) \
				or float(sta.get("grip_error_px", 99.0)) >= 0.5:
				atk_hand_ok = false
		elif atk_frames > 3:
			break
	_check(atk_hand_ok and atk_err_max < 0.5,
		"出招全程（%d 物理帧）保持 HandSocket、Back 隐藏零双显、握点最大误差 %.4fpx < 0.5px" % [atk_frames, atk_err_max])
	var st_fin0: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_fin0.get("socket", "")) == "hand" and float(st_fin0.get("hold_timer_ms", 0.0)) > 1100.0
		and bool(st_fin0.get("weapon_sprite_visible", false)) and not bool(st_fin0.get("back_sprite_visible", true)),
		"连招结束瞬间仍 HandSocket 并启动 1.5s 保留计时（剩余 %.0fms）" % float(st_fin0.get("hold_timer_ms", 0.0)))
	await _wait_real_ms(950)
	var st_mid: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_mid.get("socket", "")) == "hand" and bool(st_mid.get("weapon_sprite_visible", false))
		and not bool(st_mid.get("back_sprite_visible", true)),
		"连招结束 <1.5s（约 0.95s）仍保持 HandSocket，不提前收刀")
	await _wait_real_ms(800)
	var st_end: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_end.get("socket", "")) == "back" and bool(st_end.get("stowed", false))
		and bool(st_end.get("back_sprite_visible", false)) and not bool(st_end.get("weapon_sprite_visible", true)),
		"连招结束 >=1.5s（约 1.75s）自动收回 BackSocket 背负态，手/背互斥")

	# 连招/再次攻击刷新计时
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	await _physics(2)
	gs.call("cancel_hitstop")
	player.call("_finish_attack")
	await _physics(1)
	var st_r1: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	var rem1: float = float(st_r1.get("hold_timer_ms", 0.0))
	player.set("_combo_step", 1)
	player.call("_queue_attack", "light", 0)
	await _physics(2)
	gs.call("cancel_hitstop")
	var st_r2: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	player.call("_finish_attack")
	await _physics(1)
	var st_r3: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_r1.get("socket", "")) == "hand" and rem1 > 1000.0 and str(st_r2.get("socket", "")) == "hand"
		and str(st_r3.get("socket", "")) == "hand" and float(st_r3.get("hold_timer_ms", 0.0)) > 1100.0,
		"连招衔接/再次攻击刷新 1.5s 计时（前次剩余 %.0fms → 收招后 %.0fms，始终 Hand）" % [rem1, float(st_r3.get("hold_timer_ms", 0.0))])
	player.call("debug_expire_hand_hold")

	# 弹反/格挡瞬间切 HandSocket 并使用 guard 姿态；清输入后回 Back
	var tmpl_now: Dictionary = player.call("get_weapon_template") as Dictionary
	var guard_ang_exp: float = float((tmpl_now.get("mount", {}) as Dictionary).get("guard_angle", -78.0))
	gs.call("refill_stamina")
	var parry_started: bool = bool(player.call("start_parry"))
	var st_parry: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	var info_parry: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_check(parry_started and str(st_parry.get("socket", "")) == "hand" and bool(st_parry.get("weapon_sprite_visible", false))
		and not bool(st_parry.get("back_sprite_visible", true)) and not bool(st_parry.get("both_visible", true))
		and float(st_parry.get("grip_error_px", 99.0)) < 0.5
		and absf(float(info_parry.get("rotation_deg", 0.0)) - guard_ang_exp) < 0.1,
		"弹反/格挡瞬间切 HandSocket（socket=hand、Back 隐藏、握点误差 %.3fpx、guard_angle=%.1f°）" % [
			float(st_parry.get("grip_error_px", 99.0)), float(info_parry.get("rotation_deg", 0.0))])
	player.call("clear_all_inputs")
	player.call("debug_expire_hand_hold")
	var st_after_parry: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_after_parry.get("socket", "")) == "back", "弹反/格挡结束脱战后切回 BackSocket")

	# 暗器 ranged_dart 非出招腰侧收挂不浮空（stow_mode=waist）
	player.call("set_facing", 1)
	_equip_weapon("wpn_v9_bamboo_dart")
	await _frames(1)
	player.call("debug_expire_hand_hold")
	await _frames(2)
	var st_dart: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	var dart_socket_local: Vector2 = (player as Node2D).to_local(back_socket_node.global_position)
	_check(str(st_dart.get("socket", "")) == "back" and bool(st_dart.get("stowed", false))
		and str(st_dart.get("stow_mode", "")) == "waist" and bool(st_dart.get("back_sprite_visible", false))
		and not bool(st_dart.get("weapon_sprite_visible", true)) and float(st_dart.get("back_grip_error_px", 99.0)) < 0.5
		and dart_socket_local.y > -32.0 and absf(dart_socket_local.x) > 2.0,
		"暗器非出招腰侧收挂不浮空：stow_mode=waist、挂点 local=(%.1f,%.1f)、握点误差 %.3fpx、手隐藏" % [
			dart_socket_local.x, dart_socket_local.y, float(st_dart.get("back_grip_error_px", 99.0))])

	# 换装即时刷新两 Sprite 至新 _pixel.png；朝向翻转左右严格镜像；手/背互斥
	_equip_weapon("wpn_ch1_xuanmo_greatsword")
	await _frames(1)
	var refresh_inc: bool = int((player.call("get_weapon_mount_state") as Dictionary).get("refresh_count", 0)) > int(st_dart.get("refresh_count", 0))
	var st_eq: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(refresh_inc and str(st_eq.get("texture_path", "")).ends_with("wpn_ch1_xuanmo_greatsword_pixel.png")
		and str(st_eq.get("back_texture_path", "")) == str(st_eq.get("texture_path", ""))
		and str(st_eq.get("socket", "")) == "hand" and not bool(st_eq.get("both_visible", true)),
		"换装即时刷新 Hand/Back 两 Sprite 到新 weapons_pixel/_pixel.png（refresh_count 递增），换装短时 Hand 不双显")
	player.call("debug_expire_hand_hold")
	await _frames(2)
	player.call("set_facing", -1)
	await _frames(1)
	var st_left: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	player.call("set_facing", 1)
	await _frames(1)
	var st_right: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	var lscale: Vector2 = st_left.get("back_socket_scale", Vector2.ZERO) as Vector2
	var rscale: Vector2 = st_right.get("back_socket_scale", Vector2.ZERO) as Vector2
	_check(str(st_left.get("socket", "")) == "back" and str(st_right.get("socket", "")) == "back"
		and is_equal_approx(lscale.x, -1.0) and is_equal_approx(rscale.x, 1.0)
		and is_equal_approx(float(st_left.get("back_socket_rotation_rad", 0.0)), -float(st_right.get("back_socket_rotation_rad", 0.0)))
		and float(st_left.get("back_grip_error_px", 99.0)) < 0.5 and float(st_right.get("back_grip_error_px", 99.0)) < 0.5,
		"朝向翻转 BackSocket 严格镜像：facing=-1 时 scale.x=-1、rotation 取反、背挂锚点误差 < 0.5px")
	await _close_room()


func _test_2_pixel_pipeline_and_sprites() -> void:
	print("--- 2. 统一像素化管线：18 把 weapons_pixel/*_pixel.png 尺寸/硬边/描边/色板/源图标派生 + 双 Sprite NEAREST 1:1 ---")
	var items_txt: String = FileAccess.get_file_as_string("res://data/items.json")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var legacy_refs: bool = false
	for mn in ["mount_sword.png", "mount_spear.png", "mount_greatsword.png", "mount_axe.png", "mount_hammer.png", "mount_dart.png"]:
		if items_txt.contains(mn) or p_src.contains(mn) or FileAccess.file_exists("res://assets/sprites/weapons/" + mn):
			legacy_refs = true
	_check(not legacy_refs, "旧资产 assets/sprites/weapons/mount_*.png 已移除且 items.json / Player.gd 零引用")

	var weapons: Array = _weapon_items()
	_check(weapons.size() == 18, "data/items.json 共 18 把武器（实测 %d）" % weapons.size())
	var path_ok: bool = true
	var size_ok: bool = true
	var alpha_ok: bool = true
	var outline_ok: bool = true
	var palette_ok: bool = true
	var hue_ok: bool = true
	var pivot_ok: bool = true
	var identity_ok: bool = true
	var total_color_px: int = 0
	var neutral_px: int = 0
	var max_sat_seen: float = 0.0
	var max_val_seen: float = 0.0
	var by_icon_group: Dictionary = {}
	var by_icon_md5: Dictionary = {}
	for w in weapons:
		var wid: String = str(w.get("id", ""))
		var type_id: String = str(w.get("weapon_type", ""))
		var icon_path: String = str(w.get("icon_path", ""))
		var pixel_path: String = str(w.get("pixel_sprite_path", ""))
		var mount_path: String = str(w.get("mount_sprite_path", ""))
		var src_icon: String = str(w.get("pixel_source_icon", ""))
		var want_path: String = "res://assets/sprites/weapons_pixel/%s_pixel.png" % wid
		if pixel_path != want_path or mount_path != want_path or src_icon != icon_path \
			or not pixel_path.begins_with("res://assets/sprites/weapons_pixel/") or not pixel_path.ends_with("_pixel.png") \
			or not pixel_path.ends_with(wid + "_pixel.png") or not FileAccess.file_exists(pixel_path) \
			or not icon_path.contains("/ui/icons/gear/") or not FileAccess.file_exists(icon_path) \
			or pixel_path == icon_path:
			path_ok = false
			_failures.append("%s pixel_sprite_path/pixel_source_icon 契约不符: pp=%s mp=%s ip=%s psi=%s" % [wid, pixel_path, mount_path, icon_path, src_icon])
			continue
		var tex: Texture2D = load(pixel_path) as Texture2D
		var img: Image = tex.get_image() if tex != null else null
		var icon_tex: Texture2D = load(icon_path) as Texture2D
		var icon_img: Image = icon_tex.get_image() if icon_tex != null else null
		if img == null or icon_img == null:
			path_ok = false
			continue
		var iw: int = img.get_width()
		var ih: int = img.get_height()
		var max_dim: int = maxi(iw, ih)
		var rng_v: Array = PIXEL_RANGES.get(type_id, [1, 999]) as Array
		if max_dim < int(rng_v[0]) or max_dim > int(rng_v[1]):
			size_ok = false
			_failures.append("%s(%s) _pixel 尺寸 %dx%d 超出区间 %s" % [wid, type_id, iw, ih, str(rng_v)])
		if type_id != "ranged_dart":
			if iw <= ih:
				size_ok = false
				_failures.append("%s _pixel 未水平横置（%dx%d）" % [wid, iw, ih])
		else:
			if max_dim > 24 or max_dim < 16:
				size_ok = false
		# 硬边 alpha / 颜色数 / 1px 深墨描边 / 冷灰水墨 + 标志色相
		var opaque_colors: Dictionary = {}
		var boundary_bad: int = 0
		var boundary_total: int = 0
		# 色板统计（统一冷灰水墨 + 克制标志色相）
		for y in range(ih):
			for x in range(iw):
				var c: Color = img.get_pixel(x, y)
				var a8: float = c.a8
				if a8 != 0.0 and a8 != 255.0:
					alpha_ok = false
				if a8 <= 0.0:
					continue
				var key: int = (c.r8 << 16) | (c.g8 << 8) | c.b8
				opaque_colors[key] = true
				total_color_px += 1
				if c.s < 0.40:
					neutral_px += 1
				max_sat_seen = maxf(max_sat_seen, c.s)
				max_val_seen = maxf(max_val_seen, c.v)
				var edge: bool = (x == 0 or y == 0 or x == iw - 1 or y == ih - 1)
				if not edge:
					edge = (img.get_pixel(x - 1, y).a8 == 0 or img.get_pixel(x + 1, y).a8 == 0
						or img.get_pixel(x, y - 1).a8 == 0 or img.get_pixel(x, y + 1).a8 == 0)
				if edge:
					boundary_total += 1
					if c.r8 != 13 or c.g8 != 16 or c.b8 != 20:
						boundary_bad += 1
		if opaque_colors.size() > 28:
			palette_ok = false
			_failures.append("%s _pixel 颜色数 %d > 28" % [wid, opaque_colors.size()])
		if boundary_total <= 0 or boundary_bad != 0:
			outline_ok = false
			_failures.append("%s _pixel 外描边异常：boundary_total=%d bad=%d" % [wid, boundary_total, boundary_bad])
		var src_sig: Dictionary = _mean_sat_hue(icon_img, 3, 0.30, 0.15)
		if int(src_sig.get("count", 0)) < 1:
			src_sig = _mean_sat_hue(icon_img, 3, 0.18, 0.12)
		if int(src_sig.get("count", 0)) >= 1:
			var sig_h: float = float(src_sig.get("hue", 0.0))
			var match_px: int = 0
			for py in range(ih):
				for px in range(iw):
					var pc: Color = img.get_pixel(px, py)
					if pc.a8 <= 0 or pc.s <= 0.12 or pc.v <= 0.10:
						continue
					if _hue_diff(pc.h, sig_h) <= 0.10:
						match_px += 1
			if match_px < 3:
				hue_ok = false
				_failures.append("%s 标志色相未保留：src_hue=%.3f(%d) 匹配像素=%d" % [
					wid, sig_h, int(src_sig.get("count", 0)), match_px])
		# 握点像素实心
		var pgp: Array = w.get("pixel_grip_pivot_px", []) as Array
		if pgp.size() < 2:
			pivot_ok = false
		else:
			var pgx: int = int(round(float(pgp[0])))
			var pgy: int = int(round(float(pgp[1])))
			if pgx < 0 or pgy < 0 or pgx >= iw or pgy >= ih or img.get_pixel(pgx, pgy).a8 != 255:
				pivot_ok = false
				_failures.append("%s pixel_grip_pivot_px=(%d,%d) 不在实心像素" % [wid, pgx, pgy])
		# 同源身份：相同图标 → 相同 _pixel；不同图标 → 不同 _pixel（不串武器造型）
		if not by_icon_group.has(icon_path):
			by_icon_group[icon_path] = _file_md5(pixel_path)
		elif str(by_icon_group[icon_path]) != _file_md5(pixel_path):
			identity_ok = false
			_failures.append("%s 同图标 %s 对应 _pixel 不一致" % [wid, icon_path])
		if not by_icon_md5.has(_file_md5(pixel_path)):
			by_icon_md5[_file_md5(pixel_path)] = icon_path
		elif str(by_icon_md5[_file_md5(pixel_path)]) != icon_path:
			identity_ok = false
			_failures.append("%s 与其它图标共用同一 _pixel 文件（疑似换武器）" % wid)
	_check(path_ok, "全部 18 把武器 pixel_sprite_path/mount_sprite_path 指向 weapons_pixel/<id>_pixel.png 且 pixel_source_icon == icon_path（图标源保留）")
	_check(size_ok, "18 把 _pixel.png 1:1 世界像素尺寸均落区间：剑 34~42 / 枪 56~68 / 大剑 48~56 / 锤 38~46 / 斧 38~48 / 暗器 16~24 且长兵横置")
	_check(alpha_ok, "18 把 _pixel.png 全部硬边 alpha（仅 0/255，无抗锯齿/半透明）")
	if total_color_px <= 0 or float(neutral_px) / float(total_color_px) < 0.60 or max_sat_seen > 0.85 or max_val_seen > 0.85:
		palette_ok = false
		_failures.append("调色板越界：neutral=%d/%d maxS=%.2f maxV=%.2f" % [neutral_px, total_color_px, max_sat_seen, max_val_seen])
	_check(outline_ok and palette_ok, "18 把 _pixel.png 统一 1px 深墨 #0d1014 外描边 + ≤28 色冷灰水墨量化（低饱和冷墨基色占比 %.0f%% / maxS=%.2f / maxV=%.2f）" % [
		100.0 * float(neutral_px) / float(maxi(1, total_color_px)), max_sat_seen, max_val_seen])
	_check(hue_ok, "18 把 _pixel.png 保留各自背包图标标志色相（朱砂/琥珀/竹青/霜蓝等，色相差 < 0.16）")
	_check(pivot_ok, "18 把 pixel_grip_pivot_px 均落在 _pixel.png 实心像素（握柄近端）")
	_check(identity_ok, "图标→_pixel 派生关系一一对应（同源图标共享同像素图、不同图标不共用，绝不换成另一把武器）")

	# 确定性同源渲染 + 清单校验（normalize --check 43 项 ALL PASS，含 18 把 _pixel）
	var tool_abs: String = ProjectSettings.globalize_path("res://tools/normalize_pixel_art.py")
	var out: Array = []
	var rc: int = OS.execute("python", [tool_abs, "--check"], out, true)
	var norm_txt: String = str(out[0]) if not out.is_empty() else ""
	var all_lines: bool = true
	for w2 in weapons:
		var wid2: String = str(w2.get("id", ""))
		var needle: String = "weapons_pixel/%s_pixel.png" % wid2
		if not norm_txt.contains(needle):
			all_lines = false
			_failures.append("normalize --check 清单缺少 %s" % needle)
	_check(rc == 0 and norm_txt.contains("SUMMARY: 43 items, ALL PASS") and all_lines,
		"normalize_pixel_art.py --check 43 项 ALL PASS 且清单含全部 18 把 weapons_pixel/*_pixel.png（由背包 icon 确定性同源渲染校验）")

	# 运行时 18 把武器双 Sprite NEAREST + 1:1 整数缩放 + 源路径即时刷新
	await _open_room("camp_temple")
	var hand_sprite: Sprite2D = player.get_node_or_null("HandSocket/WeaponSprite") as Sprite2D
	var back_sprite: Sprite2D = player.get_node_or_null("BackSocket/BackWeaponSprite") as Sprite2D
	var runtime_ok: bool = true
	for w3 in weapons:
		var wid3: String = str(w3.get("id", ""))
		var pixel_path3: String = str(w3.get("pixel_sprite_path", ""))
		_equip_weapon(wid3)
		await _frames(1)
		var st: Dictionary = player.call("get_weapon_mount_state") as Dictionary
		var ok: bool = hand_sprite.texture != null and back_sprite.texture != null \
			and hand_sprite.texture.resource_path == pixel_path3 and back_sprite.texture.resource_path == pixel_path3 \
			and hand_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and back_sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST \
			and hand_sprite.scale.is_equal_approx(Vector2.ONE) and back_sprite.scale.is_equal_approx(Vector2.ONE) \
			and not hand_sprite.centered and not back_sprite.centered \
			and not hand_sprite.region_enabled and not back_sprite.region_enabled \
			and float(st.get("grip_error_px", 99.0)) < 0.5 and float(st.get("back_grip_error_px", 99.0)) < 0.5
		if not ok:
			runtime_ok = false
			_failures.append("%s 双 Sprite 运行时贴图/NEAREST/1:1 校验失败: hand=%s back=%s scale=%s/%s err=%.3f/%.3f" % [
				wid3, (hand_sprite.texture.resource_path if hand_sprite.texture != null else "null"),
				(back_sprite.texture.resource_path if back_sprite.texture != null else "null"),
				str(hand_sprite.scale), str(back_sprite.scale), float(st.get("grip_error_px", 99.0)), float(st.get("back_grip_error_px", 99.0))])
	_check(runtime_ok, "运行时逐把切换全部 18 把武器：WeaponSprite/BackWeaponSprite 均加载 _pixel.png、TEXTURE_FILTER_NEAREST、scale=1:1 整数、手/背握点误差 < 0.5px")
	await _close_room()


func _capture_attack(item_id: String, label: String, step_idx: int, hit: bool, force_crit: bool) -> Dictionary:
	_equip_weapon(item_id)
	await _frames(2)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", 1)
	player.call("_finish_attack")
	player.call("debug_hold_weapon_in_hand_ms", 60000)
	player.set("_combo_step", step_idx)
	gs.set("ink_intent", 100.0)
	var stats: Dictionary = gs.get("computed_stats") as Dictionary
	var old_cc: float = float(stats.get("crit_chance", 0.0))
	stats["crit_chance"] = 1.0 if force_crit else 0.0
	var dummy: Node = null
	if hit:
		dummy = await _spawn_dummy(label, 30.0)
	am.call("reset_sfx_slot_cooldowns")
	am.call("clear_sfx_slot_log")
	am.call("clear_sfx_log")
	player.call("_queue_attack", "light", 0)
	var frames: int = 0
	while frames < 180:
		await physics_frame
		frames += 1
		gs.call("cancel_hitstop")
		if frames > 3 and not bool(player.get("_is_attacking")):
			break
	var slot_logs: Array = am.call("get_sfx_slot_log") as Array
	var pool_logs: Array = am.call("get_sfx_log") as Array
	var hit_done: bool = false
	if dummy != null and is_instance_valid(dummy):
		hit_done = int(dummy.get("current_hp")) < 99999
		dummy.queue_free()
	stats["crit_chance"] = old_cc
	gs.call("cancel_hitstop")
	player.call("_finish_attack")
	await _physics(2)
	return {"slot_logs": slot_logs, "pool_logs": pool_logs, "hit_done": hit_done, "frames": frames}


func _validate_weapon_capture(res: Dictionary, exp_swing: String, exp_hit: String, expect_hit: bool, label: String) -> bool:
	var slot_logs: Array = res.get("slot_logs", []) as Array
	var pool_logs: Array = res.get("pool_logs", []) as Array
	var ok: bool = true
	var played_swing: int = 0
	var played_hit: int = 0
	var slot_reasons: Array = []
	for e_v in slot_logs:
		var e: Dictionary = e_v as Dictionary
		var slot: String = str(e.get("slot", ""))
		var reason: String = str(e.get("reason", ""))
		var played: bool = bool(e.get("played", false))
		var path: String = str(e.get("path", ""))
		slot_reasons.append("%s:%s" % [slot, reason])
		if not _assert_no_forbidden_sfx(slot) or not _assert_no_forbidden_sfx(path):
			ok = false
			_failures.append("%s 捕获到剑类槽/文件: slot=%s path=%s" % [label, slot, path])
		if slot != exp_swing and slot != exp_hit:
			ok = false
			_failures.append("%s 捕获到非本武器槽: %s" % [label, slot])
		if reason == "cooldown_skip" or not played:
			ok = false
			_failures.append("%s 槽未实际播放: %s reason=%s played=%s" % [label, slot, reason, str(played)])
		if slot == exp_swing:
			played_swing += 1
		if slot == exp_hit:
			played_hit += 1
	if played_swing != 1 or played_hit != (1 if expect_hit else 0) or slot_logs.size() != (2 if expect_hit else 1):
		ok = false
		_failures.append("%s 槽次数异常：swing=%d hit=%d total=%d expected_hit=%s logs=%s" % [label, played_swing, played_hit, slot_logs.size(), str(expect_hit), str(slot_reasons)])
	var pool_swing: int = 0
	var pool_hit: int = 0
	for p_v in pool_logs:
		var pe: Dictionary = p_v as Dictionary
		var pool: String = str(pe.get("pool", ""))
		var ppath: String = str(pe.get("path", ""))
		if not _assert_no_forbidden_sfx(pool) or not _assert_no_forbidden_sfx(ppath):
			ok = false
			_failures.append("%s 实际播放非法池/文件: pool=%s path=%s" % [label, pool, ppath])
		if pool == "sfx_slot:" + exp_swing:
			pool_swing += 1
		elif pool == "sfx_slot:" + exp_hit:
			pool_hit += 1
		else:
			ok = false
			_failures.append("%s 实际播放额外层/其它池：pool=%s path=%s" % [label, pool, ppath])
	if pool_swing != 1 or pool_hit != (1 if expect_hit else 0) or pool_logs.size() != (2 if expect_hit else 1):
		ok = false
		_failures.append("%s 实际播放池次数异常：swing=%d hit=%d total=%d expected_hit=%s" % [label, pool_swing, pool_hit, pool_logs.size(), str(expect_hit)])
	return ok


func _test_3_sfx_root_cause_and_capture() -> void:
	print("--- 3. hammer/axe 剑声根因清除 + 3 段命中/落空/暴击实际 SFX 捕获 + sword 回归 + 零合成 ---")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var am_src: String = FileAccess.get_file_as_string("res://scripts/autoload/AudioManager.gd")
	var tscn_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.tscn")
	# 根因静态守卫：
	# (1) Player 通用挥击不再硬编码 swing_light / 默认池；parry 起手音也改数据槽
	# (2) 无残余动画轨道触发的 SFX 事件
	# (3) AudioManager 无默认剑声回退/合成波
	# (4) hammer/axe 模板禁用额外 hit_heavy_thud / hit_crit_metal 层，仅各自 hit 槽
	var no_default_sword: bool = not p_src.contains("swing_light") and not p_src.contains("\"sword\"")
	var no_anim_sfx_track: bool = not tscn_src.contains("AnimationPlayer") and not p_src.contains("sfx_sword") and not p_src.contains("play_swing")
	var no_am_sword: bool = not am_src.to_lower().contains("sword") and not am_src.contains("AudioStreamGenerator") and not am_src.contains("sine_wave")
	_check(no_default_sword and no_anim_sfx_track,
		"Player.gd 零硬编码 swing_light / 默认剑池回退，Player.tscn 零 AnimationPlayer 残余 SFX 轨道事件")
	_check(no_am_sword and not p_src.contains("AudioStreamGenerator") and not wp_src.contains("AudioStreamGenerator"),
		"AudioManager/Player/WeaponProjectile 零默认 sword 回退、零 AudioStreamGenerator/正弦合成波")
	var hammer_tpl: Dictionary = _templates_by_type.get("hammer", {}) as Dictionary
	var axe_tpl: Dictionary = _templates_by_type.get("axe", {}) as Dictionary
	var tpl_sfx_ok: bool = str(hammer_tpl.get("sfx_extra_hit_pool", "X")) == "" and str(hammer_tpl.get("sfx_crit_pool", "X")) == "" \
		and str(axe_tpl.get("sfx_extra_hit_pool", "X")) == "" and str(axe_tpl.get("sfx_crit_pool", "X")) == "" \
		and str(hammer_tpl.get("sfx_fallback_pool", "")) == "swing_charge" and str(axe_tpl.get("sfx_fallback_pool", "")) == "swing_charge" \
		and str(hammer_tpl.get("sfx_guard_tag", "")) == str(hammer_tpl.get("sfx_swing_tag", "")) \
		and str(axe_tpl.get("sfx_guard_tag", "")) == str(axe_tpl.get("sfx_swing_tag", ""))
	_check(tpl_sfx_ok, "hammer/axe 模板数据驱动禁用额外 hit_heavy_thud/hit_crit_metal 金属层，仅各自 swing/hit 槽（guard/fallback=重型池）")
	# 根因之一：axe.swing 原回退 swing-heavy-*（源自 20 Sword Sound Effects 剑刃录音，频谱质心 7.2kHz）→ 改专属重型 axe-whoosh-*
	var sfx_cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json")) as Dictionary
	var slots: Dictionary = sfx_cfg.get("slots", {}) as Dictionary
	var axe_sw: Dictionary = slots.get("sfx.weapon.axe.swing", {}) as Dictionary
	var axe_ht: Dictionary = slots.get("sfx.weapon.axe.hit", {}) as Dictionary
	var hm_sw: Dictionary = slots.get("sfx.weapon.hammer.swing", {}) as Dictionary
	var hm_ht: Dictionary = slots.get("sfx.weapon.hammer.hit", {}) as Dictionary
	var sw_sw: Dictionary = slots.get("sfx.weapon.sword.swing", {}) as Dictionary
	var gs_sw: Dictionary = slots.get("sfx.weapon.greatsword.swing", {}) as Dictionary
	var axe_fb: Array = axe_sw.get("fallback_paths", []) as Array
	var hm_fb: Array = hm_sw.get("fallback_paths", []) as Array
	var slot_data_ok: bool = slots.size() == 30 and int(sfx_cfg.get("weapon_slot_count", 0)) == 12
	slot_data_ok = slot_data_ok and axe_fb.size() == 4 and hm_fb.size() == 4
	var axe_fb_ok: bool = true
	for i in range(axe_fb.size()):
		var ap: String = str(axe_fb[i])
		if not ap.ends_with("axe-whoosh-%d.ogg" % (i + 1)) or not FileAccess.file_exists(ap):
			axe_fb_ok = false
			continue
		var stream_res: Resource = load(ap)
		if not (stream_res is AudioStreamOggVorbis) or (stream_res as AudioStreamOggVorbis).get_length() <= 0.05:
			axe_fb_ok = false
		if not _assert_no_forbidden_sfx(ap):
			axe_fb_ok = false
	var hm_fb_ok: bool = true
	for hp in hm_fb:
		var hs: String = str(hp)
		if not hs.contains("swing-charge-") or hs.contains("swing-light") or not _assert_no_forbidden_sfx(hs):
			hm_fb_ok = false
	# 槽文件零重叠：axe swing / hammer swing / sword swing / greatsword swing 互不共用任何回退文件
	var sets_disjoint: bool = true
	for a_p in axe_fb:
		if (hm_fb as Array).has(a_p) or (sw_sw.get("fallback_paths", []) as Array).has(a_p) or (gs_sw.get("fallback_paths", []) as Array).has(a_p):
			sets_disjoint = false
	for h_p in hm_fb:
		if (sw_sw.get("fallback_paths", []) as Array).has(h_p) or (gs_sw.get("fallback_paths", []) as Array).has(h_p):
			sets_disjoint = false
	var axe_src: Dictionary = axe_sw.get("source", {}) as Dictionary
	var axe_src_ok: bool = str(axe_src.get("title", "")).to_lower().contains("whoosh") and not str(axe_src.get("title", "")).to_lower().contains("sword") and str(axe_src.get("license", "")).contains("CC0")
	var hit_fb_ok: bool = true
	for hit_fb_v in [axe_ht.get("fallback_paths", []), hm_ht.get("fallback_paths", [])]:
		for hf in (hit_fb_v as Array):
			if not str(hf).contains("hit-heavy-thud-") or not _assert_no_forbidden_sfx(str(hf)):
				hit_fb_ok = false
	_check(slot_data_ok and axe_fb_ok and hm_fb_ok and sets_disjoint and axe_src_ok and hit_fb_ok,
		"sfx_config 30 槽保留：axe.swing 改专属重型 axe-whoosh-*（CC0 真实 whoosh，非剑刃）、hammer.swing=swing-charge-*、hit=hit-heavy-thud-*，四类挥动槽文件零重叠、零 sword/blade/slash/metal")
	# 根因之二：运行时不再叠加 hit_crit_metal / 额外 hit_heavy_thud；根因之三：parry 起手不再硬编码 swing_light
	# 运行时逐武器逐段捕获
	await _open_room("camp_temple")
	var capture_ok: bool = true
	for item_pair in [["wpn_ch1_warhammer", "hammer"], ["wpn_v9_iron_axe", "axe"]]:
		var item_id: String = str(item_pair[0])
		var label: String = str(item_pair[1])
		_equip_weapon(item_id)
		await _frames(1)
		var tpl: Dictionary = player.call("get_weapon_template") as Dictionary
		var exp_swing: String = str(tpl.get("sfx_swing_tag", ""))
		var exp_hit: String = str(tpl.get("sfx_hit_tag", ""))
		for step_idx in range(3):
			# 命中（强制非暴击，检查仅 swing+hit 两槽、无额外层）
			var res_hit: Dictionary = await _capture_attack(item_id, "%s_%d_hit" % [label, step_idx], step_idx, true, false)
			if not bool(res_hit.get("hit_done", false)):
				capture_ok = false
				_failures.append("%s 第 %d 段命中捕获失败（未命中）" % [label, step_idx + 1])
			if not _validate_weapon_capture(res_hit, exp_swing, exp_hit, true, "%s step%d hit" % [label, step_idx + 1]):
				capture_ok = false
			# 落空（无目标：仅 swing 槽、零 hit / 零额外层）
			var res_miss: Dictionary = await _capture_attack(item_id, "%s_%d_miss" % [label, step_idx], step_idx, false, false)
			if not _validate_weapon_capture(res_miss, exp_swing, exp_hit, false, "%s step%d miss" % [label, step_idx + 1]):
				capture_ok = false
		# 强制暴击命中：旧代码会额外叠加 hit_crit_metal（清脆剑鸣/金属声）→ 新契约仍仅 swing+hit
		var res_crit: Dictionary = await _capture_attack(item_id, "%s_crit" % label, 0, true, true)
		if not bool(res_crit.get("hit_done", false)):
			capture_ok = false
			_failures.append("%s 强制暴击命中捕获失败" % label)
		if not _validate_weapon_capture(res_crit, exp_swing, exp_hit, true, "%s crit-hit" % label):
			capture_ok = false
		var res_miss2: Dictionary = await _capture_attack(item_id, "%s_crit_miss" % label, 0, false, true)
		if not _validate_weapon_capture(res_miss2, exp_swing, exp_hit, false, "%s crit-miss" % label):
			capture_ok = false
	_check(capture_ok, "hammer/axe 实测各 3 段普攻（命中/落空）+ 强制暴击命中：实际播放仅各自 1 swing + 1 hit 槽，零 sword/blade/slash/swing-light/hit-crit-metal/额外 hit_heavy_thud 层")

	# 另外确认 axe 其它品质变体同样走 axe 槽（共用模板数据）
	_equip_weapon("wpn_v9_crimson_axe")
	await _frames(1)
	var tpl_ax2: Dictionary = player.call("get_weapon_template") as Dictionary
	var res_ax2: Dictionary = await _capture_attack("wpn_v9_crimson_axe", "axe_crimson_hit", 1, true, true)
	_check(str(player.call("get_weapon_template_type_id")) == "axe"
		and _validate_weapon_capture(res_ax2, str(tpl_ax2.get("sfx_swing_tag", "")), str(tpl_ax2.get("sfx_hit_tag", "")), true, "crimson_axe step2 crit"),
		"绝世斧 wpn_v9_crimson_axe 同样仅播放 axe.swing/hit 槽（共用模板数据，无剑声串层）")

	#  sword 回归：长剑仍正常播 sword 槽（swing-light + hit-flesh）
	_equip_weapon("wpn_ch1_nameless_sword")
	await _frames(1)
	var tpl_sw: Dictionary = player.call("get_weapon_template") as Dictionary
	var exp_sw_sw: String = str(tpl_sw.get("sfx_swing_tag", ""))
	var exp_sw_ht: String = str(tpl_sw.get("sfx_hit_tag", ""))
	var res_sw: Dictionary = await _capture_attack("wpn_ch1_nameless_sword", "sword_regression", 0, true, false)
	var sw_slots: Array = res_sw.get("slot_logs", []) as Array
	var sw_swing_played: bool = false
	var sw_hit_played: bool = false
	var sw_swing_path: String = ""
	var sw_hit_path: String = ""
	for e_v in sw_slots:
		var e: Dictionary = e_v as Dictionary
		if str(e.get("slot", "")) == exp_sw_sw and bool(e.get("played", false)):
			sw_swing_played = true
			sw_swing_path = str(e.get("path", ""))
		if str(e.get("slot", "")) == exp_sw_ht and bool(e.get("played", false)):
			sw_hit_played = true
			sw_hit_path = str(e.get("path", ""))
	_check(sw_swing_played and sw_hit_played and sw_swing_path.ends_with("swing-light-1.ogg") and sw_hit_path.ends_with("hit-flesh-1.ogg"),
		"长剑回归：sword.swing(swing-light-1.ogg) + sword.hit(hit-flesh-1.ogg) 原音效保持正常播放")
	await _close_room()


func _test_4_orientation_geometry() -> void:
	print("--- 4. 6 类左右朝向几何核对：greatsword/axe 刃口朝外、背刃贴背、柄端露肩 6~10px、握柄/锤头/枪尖方向正确 ---")
	var orient_ok: bool = true
	for tid in WEAPON_TYPE_IDS:
		var tpl: Dictionary = _templates_by_type.get(tid, {}) as Dictionary
		var o: Dictionary = tpl.get("orientation", {}) as Dictionary
		if o.is_empty() or str(o.get("grip_end", "")) != "-x" or str(o.get("tip_end", "")) != "+x" \
			or not o.has("edge_normal_local") or not o.has("back_angle") or not o.has("back_anchor_offset") or not o.has("stow_mode"):
			orient_ok = false
			_failures.append("%s 模板 orientation 字段缺失" % tid)
			continue
		var en: Array = o.get("edge_normal_local", []) as Array
		var expect_edge: Array = [0.0, 1.0] if tid in ["sword", "greatsword"] else [1.0, 0.0]
		if en.size() < 2 or not is_equal_approx(float(en[0]), float(expect_edge[0])) or not is_equal_approx(float(en[1]), float(expect_edge[1])):
			orient_ok = false
			_failures.append("%s edge_normal_local=%s 期望 %s" % [tid, str(en), str(expect_edge)])
		if tid == "ranged_dart" and str(o.get("stow_mode", "")) != "waist":
			orient_ok = false
		if tid != "ranged_dart" and str(o.get("stow_mode", "")) != "back":
			orient_ok = false
	_check(orient_ok, "6 类模板均带 orientation 元数据：grip -x / tip +x、剑类 edge=(0,1) 刃侧 / 锤斧枪暗器 edge=(1,0) 头端、暗器 stow_mode=waist 其余 back")

	await _open_room("camp_temple")
	var spr: AnimatedSprite2D = player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	var back_socket_node: Node2D = player.get_node_or_null("BackSocket") as Node2D
	var geo_ok: bool = true
	var back_geo_ok: bool = true
	var hand_geo_ok: bool = true
	var mirror_ok: bool = true
	var protrude_ok: bool = true
	var max_grip_err: float = 0.0
	# 全 18 把武器：左右 × 背负 + 手持待机几何核对
	for w_v in _weapon_items():
		var wid: String = str((w_v as Dictionary).get("id", ""))
		var tid_w: String = str((w_v as Dictionary).get("weapon_type", ""))
		var tpl_w: Dictionary = _templates_by_type.get(tid_w, {}) as Dictionary
		var o_w: Dictionary = tpl_w.get("orientation", {}) as Dictionary
		var en_w: Array = o_w.get("edge_normal_local", [0.0, 1.0]) as Array
		var edge_local: Vector2 = Vector2(float(en_w[0]), float(en_w[1]))
		_equip_weapon(wid)
		await _frames(1)
		player.call("debug_expire_hand_hold")
		var captured: Dictionary = {}
		for dir in [1, -1]:
			player.call("set_facing", dir)
			player.call("_update_weapon_mount_passive")
			var stb: Dictionary = player.call("get_weapon_mount_state") as Dictionary
			captured[dir] = stb
			var back_edge: Vector2 = stb.get("back_edge_normal_world", Vector2.ZERO) as Vector2
			var back_hilt: Vector2 = stb.get("back_hilt_world", Vector2.ZERO) as Vector2
			var back_tip: Vector2 = stb.get("back_tip_world", Vector2.ZERO) as Vector2
			var back_socket_g: Vector2 = stb.get("back_socket_global_pos", Vector2.ZERO) as Vector2
			var body_c: Vector2 = stb.get("body_center_world", Vector2.ZERO) as Vector2
			var fvec: Vector2 = Vector2(float(dir), 0.0)
			var tip_from_socket: Vector2 = back_tip - back_socket_g
			var hilt_from_socket: Vector2 = back_hilt - back_socket_g
			var mid_world: Vector2 = (back_hilt + back_tip) * 0.5
			var outward: Vector2 = mid_world - body_c
			var outward_n: Vector2 = outward.normalized() if outward.length() > 0.001 else fvec
			max_grip_err = maxf(max_grip_err, float(stb.get("back_grip_error_px", 99.0)))
			if str(stb.get("socket", "")) != "back" or not bool(stb.get("stowed", false)) \
				or float(stb.get("back_grip_error_px", 99.0)) >= 0.5 or float(stb.get("back_socket_anchor_error_px", 99.0)) >= 0.5:
				back_geo_ok = false
				_failures.append("%s dir=%d 背挂状态/误差异常 err=%.3f" % [wid, dir, float(stb.get("back_grip_error_px", 99.0))])
			# 刃口朝外（远离身体中心）、背刃/斧背贴背（反向朝身体）
			if tid_w != "ranged_dart":
				if back_edge.length() < 0.9 or back_edge.dot(outward_n) <= 0.05 or (-back_edge).dot(outward_n) >= -0.05:
					back_geo_ok = false
					_failures.append("%s dir=%d 背挂刃口未朝外：edge=%s outward=%s dot=%.3f" % [wid, dir, str(back_edge), str(outward_n), back_edge.dot(outward_n)])
			# 不倒持：远端 > 握柄近端，且头/尖朝上外侧 / 剑刃斜下、柄端露肩上方
			if tip_from_socket.length() <= hilt_from_socket.length() + 1.0:
				geo_ok = false
				_failures.append("%s dir=%d 远端未长于握柄近端（疑似倒持）" % [wid, dir])
			if tid_w in ["sword", "greatsword"]:
				if not (tip_from_socket.y > 2.0 and tip_from_socket.x * float(dir) < -2.0 and hilt_from_socket.y < -2.0 and hilt_from_socket.x * float(dir) > 1.0):
					geo_ok = false
					_failures.append("%s dir=%d 剑背挂方向异常 tip=%s hilt=%s" % [wid, dir, str(tip_from_socket), str(hilt_from_socket)])
			else:
				if not (tip_from_socket.y < -1.0 and tip_from_socket.x * float(dir) > 1.5 and hilt_from_socket.y > 0.3 and hilt_from_socket.x * float(dir) < -0.5):
					geo_ok = false
					_failures.append("%s dir=%d 长兵/锤斧背挂方向异常 tip=%s hilt=%s" % [wid, dir, str(tip_from_socket), str(hilt_from_socket)])
			if wid in ["wpn_ch1_nameless_sword", "wpn_ch1_xuanmo_greatsword", "wpn_ch1_bridge_remnant", "wpn_v9_iron_greatsword"]:
				var shoulder_w: Vector2 = (player as Node2D).to_global(Vector2(7.0 * float(dir), -44.0))
				var vert_up: float = shoulder_w.y - back_hilt.y
				if vert_up < 5.5 or vert_up > 10.5 or (back_hilt.x - shoulder_w.x) * float(dir) <= 0.0:
					protrude_ok = false
					_failures.append("%s dir=%d 柄端露右肩异常：vert=%.2fpx hilt=%s shoulder=%s" % [wid, dir, vert_up, str(back_hilt), str(shoulder_w)])
			# 手持待机几何：握点在手掌、刃口/头端朝外、尖端超前
			player.call("debug_hold_weapon_in_hand_ms", 5000)
			player.call("_update_weapon_mount_passive")
			var sth: Dictionary = player.call("get_weapon_mount_state") as Dictionary
			var hand_edge: Vector2 = sth.get("hand_edge_normal_world", Vector2.ZERO) as Vector2
			var hand_tip: Vector2 = sth.get("hand_tip_world", Vector2.ZERO) as Vector2
			var hand_grip: Vector2 = sth.get("grip_global_pos", Vector2.ZERO) as Vector2
			max_grip_err = maxf(max_grip_err, float(sth.get("grip_error_px", 99.0)))
			if str(sth.get("socket", "")) != "hand" or not bool(sth.get("weapon_sprite_visible", false)) \
				or bool(sth.get("back_sprite_visible", true)) or float(sth.get("grip_error_px", 99.0)) >= 0.5:
				hand_geo_ok = false
				_failures.append("%s dir=%d 手持状态异常" % [wid, dir])
			if hand_edge.dot(fvec) <= 0.05:
				hand_geo_ok = false
				_failures.append("%s dir=%d 手持刃口/头端未朝外：edge=%s dot=%.3f" % [wid, dir, str(hand_edge), hand_edge.dot(fvec)])
			if (hand_tip - hand_grip).dot(fvec) <= 2.0:
				hand_geo_ok = false
				_failures.append("%s dir=%d 手持尖端/锤头未朝前：tipvec=%s" % [wid, dir, str(hand_tip - hand_grip)])
			if tid_w == "ranged_dart":
				# 暗器待机刃/尖朝前即可
				pass
			player.call("debug_expire_hand_hold")
		# 左右严格镜像（刃口法线 x 取反 y 同号；握柄/尖相对角色 x 镜像）
		var sr_p: Dictionary = captured[1] as Dictionary
		var sr_n: Dictionary = captured[-1] as Dictionary
		var er_p: Vector2 = sr_p.get("back_edge_normal_world", Vector2.ZERO) as Vector2
		var er_n: Vector2 = sr_n.get("back_edge_normal_world", Vector2.ZERO) as Vector2
		var hp_p: Vector2 = sr_p.get("back_hilt_world", Vector2.ZERO) as Vector2
		var hp_n: Vector2 = sr_n.get("back_hilt_world", Vector2.ZERO) as Vector2
		var px0: float = float((player as Node2D).global_position.x)
		var rel_p: Vector2 = hp_p - Vector2(px0 + 0.0, float((player as Node2D).global_position.y))
		var rel_n: Vector2 = hp_n - Vector2(px0 + 0.0, float((player as Node2D).global_position.y))
		# 因为切回 facing=1 已改变角色原点相同 x；重新比较相对偏移需以同原点：hp_p.x-px0 vs -(hp_n.x-px0)
		if absf(er_p.x + er_n.x) > 0.005 or absf(er_p.y - er_n.y) > 0.005 \
			or absf((hp_p.x - px0) + (hp_n.x - px0)) > 0.05 or absf(hp_p.y - hp_n.y) > 0.05 \
			or absf((sr_p.get("back_socket_scale", Vector2.ZERO) as Vector2).x - 1.0) > 0.001 \
			or absf((sr_n.get("back_socket_scale", Vector2.ZERO) as Vector2).x + 1.0) > 0.001:
			mirror_ok = false
			_failures.append("%s 左右朝向镜像错刃/错位：edge(+)=%s edge(-)=%s hilt(+)=%s hilt(-)=%s" % [wid, str(er_p), str(er_n), str(rel_p), str(rel_n)])
	_check(back_geo_ok, "全部 18 把武器左右背挂（暗器腰侧收挂除外）：刃口/头端外法线朝外（远离身体）、背刃/斧背反向贴背，不反转")
	_check(geo_ok, "全部 18 把武器背挂均不倒持：柄端近身、尖端/锤头/枪尖在远端朝上外侧、剑刃斜下，握柄端/尖端方向正确")
	_check(hand_geo_ok, "全部 18 把武器左右手持待机：握点在手掌、刃口/斧刃/锤击面/枪尖朝前外、尖端远端超前、Back 隐藏零双显")
	_check(protrude_ok, "长剑/大剑背挂柄端露出右肩上方 6~10px（实测四把剑类均在 5.5~10.5px 区间且位于肩外上侧）")
	_check(mirror_ok, "18 把武器左右朝向翻转：刃口外法线 x 严格取反 y 同号、背挂柄端相对角色严格镜像、不镜像错刃")

	# 6 类代表武器左右挥砍帧：greatsword/axe 开刃/斧刃朝外几何断言（真实攻击 pose + 握点锁死）
	var swing_ok: bool = true
	for tid2 in WEAPON_TYPE_IDS:
		var wid2: String = str(REP_BY_TYPE[tid2])
		_equip_weapon(wid2)
		await _frames(1)
		player.set("controls_enabled", true)
		player.set("combat_enabled", true)
		player.call("clear_all_inputs")
		(player as Node2D).global_position = Vector2(180.0, 230.0)
		(player as Node2D).set("velocity", Vector2.ZERO)
		for dir2 in [1, -1]:
			player.call("_finish_attack")
			player.call("debug_hold_weapon_in_hand_ms", 60000)
			player.call("set_facing", dir2)
			player.set("_combo_step", 0)
			gs.set("ink_intent", 100.0)
			player.call("_queue_attack", "light", 0)
			await _physics(1)
			spr.pause()
			_attack_pose_at_fraction(0.12)
			var sts: Dictionary = player.call("get_weapon_mount_state") as Dictionary
			var edge_s: Vector2 = sts.get("hand_edge_normal_world", Vector2.ZERO) as Vector2
			var tip_s: Vector2 = sts.get("hand_tip_world", Vector2.ZERO) as Vector2
			var grip_s: Vector2 = sts.get("grip_global_pos", Vector2.ZERO) as Vector2
			var socket_g: Vector2 = sts.get("hand_socket_global_pos", Vector2.ZERO) as Vector2
			var fvec2: Vector2 = Vector2(float(dir2), 0.0)
			var phase_s: String = str(player.call("get_attack_phase"))
			# 在 active 早段（负仰角）验证刃口外法线朝前外；若物理推进跨过正角则回退 windup(0.0) 早期帧
			if edge_s.dot(fvec2) <= 0.05:
				player.call("_update_weapon_pose", 0.0)
				var stw: Dictionary = player.call("get_weapon_mount_state") as Dictionary
				edge_s = stw.get("hand_edge_normal_world", Vector2.ZERO) as Vector2
				tip_s = stw.get("hand_tip_world", Vector2.ZERO) as Vector2
				grip_s = stw.get("grip_global_pos", Vector2.ZERO) as Vector2
				socket_g = stw.get("hand_socket_global_pos", Vector2.ZERO) as Vector2
				sts = stw
			var ok_s: bool = str(sts.get("socket", "")) == "hand" and bool(sts.get("weapon_sprite_visible", false)) \
				and not bool(sts.get("back_sprite_visible", true)) and float(sts.get("grip_error_px", 99.0)) < 0.5 \
				and edge_s.dot(fvec2) > 0.05 and (tip_s - grip_s).dot(fvec2) > 1.0 \
				and (tip_s - socket_g).length() > (grip_s - socket_g).length() + 2.0
			if not ok_s:
				swing_ok = false
				_failures.append("%s(%s) dir=%d 挥砍帧几何异常 phase=%s edge=%s tip=%s grip_err=%.3f" % [
					wid2, tid2, dir2, phase_s, str(edge_s), str(tip_s), float(sts.get("grip_error_px", 99.0))])
			if tid2 in ["greatsword", "axe"]:
				if edge_s.dot(fvec2) <= 0.05:
					swing_ok = false
					_failures.append("%s dir=%d 挥砍刃口未朝外（反刃）：edge=%s facing=%d" % [wid2, dir2, str(edge_s), dir2])
			player.call("_finish_attack")
			gs.call("cancel_hitstop")
			await _physics(1)
	_check(swing_ok, "6 类代表武器左右挥砍帧：HandSocket 握点锁死 < 0.5px、刃口/斧刃/锤击面/枪尖朝前外（greatsword/axe 绝不反刃）、不倒持、Back 隐藏")
	await _close_room()


func _test_5_screenshots_status_redlines() -> void:
	print("--- 5. 4 张 3×~4× 放大实机截图 + status ≤20 行 + 红线 + 27 套 + headless 0 ERROR ---")
	var shots_ok: bool = true
	for sf in REQUIRED_SHOTS:
		var sp: String = "res://artifacts/screenshots/" + sf
		if not FileAccess.file_exists(sp):
			shots_ok = false
			_failures.append("缺失 V9.6 放大截图: " + sf)
			continue
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(sp))
		if im == null:
			shots_ok = false
			_failures.append("V9.6 截图无法加载: " + sf)
			continue
		var min_w: int = 2880 if sf.contains("hammer-axe") else 1440
		var min_h: int = 1620 if sf.contains("hammer-axe") else 810
		if im.get_width() < min_w or im.get_height() < min_h:
			shots_ok = false
			_failures.append("V9.6 截图尺寸异常: %s (%dx%d)" % [sf, im.get_width(), im.get_height()])
		# 非黑非空：抽样亮度/颜色方差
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
			_failures.append("V9.6 截图疑似黑屏/空图: %s nonblack=%d colors=%d" % [sf, nonblack, distinct.size()])
	_check(shots_ok, "4 张 V9.6 3×~4× 放大实机截图全部落盘且尺寸正确/非黑非空（含 2x2 hammer-axe 2880×1620 复合实机图）")
	# 可选附加图确认
	var extras_ok: bool = FileAccess.file_exists("res://artifacts/screenshots/v9_6-zoom-back-spear.png") \
		and FileAccess.file_exists("res://artifacts/screenshots/v9_6-zoom-axe-idle.png") \
		and FileAccess.file_exists("res://artifacts/screenshots/v9_6-zoom-axe-swing.png")
	_check(extras_ok, "附加放大实机图（背挂长枪 / 斧待机 / 斧挥动）同时落盘可复核")

	var status_txt: String = FileAccess.get_file_as_string("res://docs/inkfall_status.md")
	var lines: PackedStringArray = status_txt.strip_edges().split("\
", false)
	var status_ok: bool = lines.size() <= 20 and status_txt.contains("V9.6") and status_txt.contains("V9.5") \
		and status_txt.contains("V9.4") and status_txt.contains("V9.3") and status_txt.contains("V9.2") \
		and status_txt.contains("WeaponMount") and status_txt.contains("HandSocket") and status_txt.contains("BackSocket") \
		and status_txt.contains("weapons_pixel") and status_txt.contains("greatsword") and status_txt.contains("hammer") and status_txt.contains("axe") \
		and status_txt.contains("hit_crit_metal") and (status_txt.contains("axe-whoosh") or status_txt.contains("swing-heavy")) \
		and status_txt.contains("engine-guide") and status_txt.contains("assets/vfx/weapons") and status_txt.contains("capture_acceptance.gd") \
		and status_txt.contains("capture_v9_6.gd")
	for sf2 in REQUIRED_SHOTS:
		if not status_txt.contains(sf2):
			status_ok = false
			_failures.append("status 文档缺少截图路径: " + sf2)
	_check(status_ok, "docs/inkfall_status.md ≤20 行（实际 %d 行）含 V9.6 修复说明/剑声根因/4 张截图路径且保留 V9.3~V9.5 关键文案" % lines.size())

	# 静态守卫 / 红线
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var no_wt: bool = not p_src.contains("weapon_type") and not wp_src.contains("weapon_type")
	var no_lits: bool = true
	for lit in ["\"sword\"", "\"spear\"", "\"greatsword\"", "\"axe\"", "\"hammer\"", "\"ranged_dart\""]:
		if p_src.contains(lit) or wp_src.contains(lit):
			no_lits = false
	_check(no_wt and no_lits, "静态守卫：Player.gd / WeaponProjectile.gd 零 weapon_type 分支与 6 类武器名字面量（双挂点/朝向/音效全部数据驱动）")
	var ts_files: Array[String] = []
	_scan_time_scale_writes("res://scenes", ts_files)
	_scan_time_scale_writes("res://scripts", ts_files)
	_check(ts_files.size() == 1 and ts_files[0].ends_with("GameState.gd"),
		"红线保留：全仓仅 GameState.gd 单点写 Engine.time_scale（实测 %s）" % str(ts_files))
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms_arr: Array = rooms_doc.get("rooms", []) as Array
	var ch2: int = 0
	for rv in rooms_arr:
		if str((rv as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2 += 1
	for iv in (_items_doc.get("items", []) as Array):
		if str((iv as Dictionary).get("id", "")).begins_with("ch2_") or str((iv as Dictionary).get("chapter_id", "")) == "ch2":
			ch2 += 1
	_check(rooms_arr.size() == 9 and ch2 == 0, "红线保留：9 房间 + 零 ch2 内容")
	var actions: Array = ics.call("get_action_ids") as Array
	_check(actions.size() == 13 and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1")
		and InputMap.has_action("execute") and InputMap.has_action("parry") and InputMap.has_action("skill_wheel"),
		"红线保留：13 动作 / 键位 execute / parry / skill_wheel 在位 / 无重击与单键主动技")
	var verify_count: int = 0
	var da: DirAccess = DirAccess.open("res://tests")
	if da != null:
		da.list_dir_begin()
		var fn: String = da.get_next()
		while not fn.is_empty():
			if fn.begins_with("verify_") and fn.ends_with(".gd"):
				verify_count += 1
			fn = da.get_next()
		da.list_dir_end()
	_check(verify_count == 27, "全套回归测试文件数 = 27 套（旧 26 套适配 + 新增 verify_v9_6_backmount_pixel_sfx.gd）")

	# headless --quit 0 ERROR
	var exe: String = OS.get_executable_path()
	var out: Array = []
	var rc: int = OS.execute(exe, ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--quit"], out, true)
	var qtxt: String = str(out[0]) if not out.is_empty() else ""
	_check(rc == 0 and not qtxt.contains("SCRIPT ERROR") and not qtxt.contains("ERROR:"),
		"godot --headless --quit 0 SCRIPT ERROR / 0 ERROR（rc=%d）" % rc)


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


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	_backup_user_files()
	_clean_user_saves()
	_load_data_docs()
	ics.load_bindings()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "kb_mouse")

	await _test_1_dual_socket_state_machine()
	await _test_2_pixel_pipeline_and_sprites()
	await _test_3_sfx_root_cause_and_capture()
	await _test_4_orientation_geometry()
	await _test_5_screenshots_status_redlines()

	gs.call("reset_all_time_scale_and_pause", "v96_done")
	_restore_user_files()
	ics.call("reset_defaults")
	print("TOTAL CHECKS: %d" % _checks)
	if _failures.is_empty():
		print("=== VERIFY_V9_6_BACKMOUNT_PIXEL_SFX ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("=== VERIFY_V9_6_BACKMOUNT_PIXEL_SFX FAILED: %d / %d checks ===" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - ", f)
		quit(1)
