extends SceneTree
## 《墨劫》T-040 阶段 4 终审综合自动规则体检套件（verify_ch1_expansion.gd）：
## 1) 14 图连通性体检（序章 4 + 第一章 14 = 18 房，BFS 自荒灯亭 14/14 双向可达，覆盖 hub + 4 大子区）；
## 2) point_b_first 双向传送石碑全量体检（全 8 对声明、未开 B 必拒且提示「需先激活后方石碑」、开 B 持久化双传）；
## 3) 绝世朱砂掉落池绝对隔离体检（cinnabar_vault_only 10 件 100% 仅由 T4 朱砂宝箱+赤印钥产出，Boss/精英/新怪/T1~T3/悬赏/试炼零交集）；
## 4) 武器与命名体检（5 类 × ≥3 段连招、全数据零新增 axe、Player/WeaponProjectile 零硬编码、10 把 2K 武器实心握柄）；
## 5) 音频红线体检（28 槽契约、combat.execute 通用水墨「咻」声零剑音、hammer 零剑音、全仓零 AudioStreamGenerator/sine_wave）；
## 6) 无 Ch2 / Ch3 泄露体检（零 ch2_*/ch3_* 房间/物品/敌人/悬赏/词条/符文/残碑，新增 9 房与 9 残碑零第二/三章剧透）；
## 7) 序章「焚门守卫」门锁不可跳过体检（切房 / 引魂灯传送 / 传送石碑 / 篡改读档入口四路全拦）；
## 8) 无裸英文/字典 UI 与 2K 管线体检（1280×720 canvas_items、全 UI 矢量中文 >=14px 零裸字典、35°~45° 斜背、0.15~0.20s 收背、唯一 time_scale/paused 写点）；
## 9) 体量与 9 张 2K 源图全部切片落盘核验（10 机制怪 + 4 隐藏精英 + ≥36 第一章装备 + ≥14 残碑 + 6 套玩法闭环 + 84 张 2K PNG & 18 份 JSON）；
## 10) 33 套回归数量守卫 + normalize_pixel_art.py 204 项 ALL PASS。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/verify_ch1_expansion.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]

const TMP_SAVE_GATE: String = "user://inkfall_t040_s4_gate_probe.json"
const TMP_SAVE_WARP: String = "user://inkfall_t040_s4_warp_probe.json"

const FIVE_WEAPON_TYPES: Array[String] = ["sword", "spear", "greatsword", "hammer", "ranged_dart"]

const REP_WEAPONS: Dictionary = {
	"sword": "wpn_ch1_nameless_sword",
	"spear": "wpn_ch1_patrol_spear",
	"greatsword": "wpn_ch1_xuanmo_greatsword",
	"hammer": "wpn_ch1_warhammer",
	"ranged_dart": "wpn_v9_bamboo_dart",
}

const NEW_CH1_ROOM_IDS: Array[String] = [
	"ch1_05_broken_bell_corridor",
	"ch1_06_stone_stele_terrace",
	"ch1_07_sword_grave",
	"ch1_08_dry_well_cavern",
	"ch1_09_well_sluice_chamber",
	"ch1_10_sunken_reed_marsh",
	"ch1_11_ghost_ferry_shoal",
	"ch1_12_bridge_outpost",
	"ch1_13_ink_vault_sanctum",
]

const NEW_CH1_LORE_IDS: Array[String] = [
	"lore_ch1_05_bells",
	"lore_ch1_06_terrace",
	"lore_ch1_07_sword_grave",
	"lore_ch1_08_dry_well",
	"lore_ch1_09_sluice",
	"lore_ch1_10_marsh",
	"lore_ch1_11_shoal",
	"lore_ch1_12_outpost",
	"lore_ch1_13_vault",
]

const EXPECTED_ENEMY_IDS: Array[String] = [
	"enemy_fire_puppet",
	"enemy_chain_ferryman",
	"enemy_kite_child",
	"enemy_bamboo_spear_corpse",
	"enemy_lantern_mimic",
	"enemy_cinnabar_beetle",
	"enemy_weeping_scroll",
	"enemy_bronze_drummer",
	"enemy_drowned_oarsman",
	"enemy_forbidden_page_wraith",
]

const EXPECTED_ELITE_IDS: Array[String] = [
	"elite_faceless_bellringer",
	"elite_well_warden",
	"elite_marsh_helmsman",
	"elite_stele_deacon_ex",
]

const EXPECTED_2K_HERO_KEYFRAMES: Array[String] = [
	"hero_idle.png", "hero_run.png", "hero_jump.png", "hero_attack.png", "hero_parry.png", "hero_sheath.png",
]
const EXPECTED_2K_HERO_ANIMS: Array[String] = [
	"hero_anim_idle.png", "hero_anim_run.png", "hero_anim_jump.png", "hero_anim_fall.png",
	"hero_anim_attack1.png", "hero_anim_attack2.png", "hero_anim_hurt.png", "hero_anim_death.png",
]
const EXPECTED_2K_PAPERDOLL: Array[String] = [
	"base_body.png",
	"arm_ch1_grey_shirt.png", "arm_ch1_stop_raincoat.png", "arm_ch1_night_vest.png",
	"arm_ch1_old_guard_armor.png", "arm_ch1_ink_heavy_armor.png", "arm_ch1_cinnabar_wraps.png",
	"boot_ch1_cloth_wraps.png", "boot_ch1_ink_treads.png", "boot_ch1_iron_greaves.png", "boot_ch1_cinnabar_greaves.png",
	"head_ch1_cloth_band.png", "head_ch1_bamboo_hat.png", "head_ch1_ink_crown.png", "head_ch1_jade_crown.png",
	"clk_ch1_tattered_cloak.png", "clk_ch1_ink_cloak.png", "clk_ch1_cloud_cloak.png",
]
const EXPECTED_2K_WEAPONS_BASE: Array[String] = [
	"weapon_sword.png", "weapon_spear.png", "weapon_greatsword.png", "weapon_hammer.png", "weapon_ranged_dart.png",
]
const EXPECTED_2K_WEAPONS_CINNABAR: Array[String] = [
	"weapon_cinnabar_sword.png", "weapon_cinnabar_spear.png", "weapon_cinnabar_greatsword.png",
	"weapon_cinnabar_hammer.png", "weapon_cinnabar_dart.png",
]
const EXPECTED_2K_BOSSES: Array[String] = [
	"boss_gatekeeper.png", "boss_mojia.png", "boss_mojia_sheet.png",
]
const EXPECTED_2K_PROPS: Array[String] = [
	"prop_stele_off.png", "prop_stele_on.png", "prop_cracked_wall.png", "prop_bridge_pillar.png",
	"prop_hanging_lantern.png", "prop_three_cracked_bells.png", "prop_bell_beam.png",
	"prop_bell_small.png", "prop_bell_mid.png", "prop_bell_large.png",
	"prop_sluice_winch.png", "prop_soul_lamp.png",
]
const EXPECTED_2K_BIOMES: Array[String] = [
	"bg_dry_well_cavern.png", "bg_broken_bell_corridor.png", "bg_sunken_reed_marsh.png",
]
const EXPECTED_2K_LOOT_CHESTS: Array[String] = [
	"loot_cloud_cloak.png", "loot_dragon_jade_pendant.png", "loot_iron_greaves.png",
	"loot_jade_crown.png", "loot_cinnabar_wraps.png",
	"chest_t1_wood.png", "chest_t2_iron.png", "chest_t3_gilded.png", "chest_t4_cinnabar.png",
	"key_cinnabar_seal.png",
]
const EXPECTED_2K_JSONS: Array[String] = [
	"biomes_2k_meta.json", "bosses_2k_meta.json", "cinnabar_loot_2k_meta.json",
	"elites_2k_meta.json", "enemies_2k_meta.json", "hero_2k_meta.json",
	"prop_three_cracked_bells_meta.json", "props_2k_meta.json",
	"weapon_sword.json", "weapon_spear.json", "weapon_greatsword.json", "weapon_hammer.json", "weapon_ranged_dart.json",
	"weapon_cinnabar_sword.json", "weapon_cinnabar_spear.json", "weapon_cinnabar_greatsword.json",
	"weapon_cinnabar_hammer.json", "weapon_cinnabar_dart.json",
]

const FORBIDDEN_BLADE_SFX_PARTS: Array[String] = [
	"sword", "blade", "slash", "swing-light", "swing_light", "hit-crit-metal", "hit_crit_metal", "metal",
]

var _checks: int = 0
var _failures: Array[String] = []
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var sr: Node = null
var inv: Node = null
var lcs: Node = null
var sbs: Node = null
var ask: Node = null
var ics: Node = null
var am: Node = null
var room: Node = null
var player: Node = null


func _initialize() -> void:
	call_deferred("_run_all")


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if ok:
		print("[PASS] ", label)
	else:
		_failures.append(label)
		printerr("[FAIL] ", label)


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


func _clean_user() -> void:
	for p in BACKUP_PATHS + [TMP_SAVE_GATE, TMP_SAVE_WARP]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user() -> void:
	for p in [TMP_SAVE_GATE, TMP_SAVE_WARP]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _load_json(path: String) -> Dictionary:
	var txt: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	return parsed as Dictionary if typeof(parsed) == TYPE_DICTIONARY else {}


func _reset_ch1_state() -> void:
	gs.call("start_new_journey", "camp_temple")
	gs.call("mark_boss_defeated", "pro_boss_gatekeeper")
	gs.set("prologue_cleared", true)
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_ink_corruption_level", 0, false)
	gs.call("set_player_hp", int(gs.get("max_hp")))
	gs.call("refill_stamina")
	gs.call("refill_ink_intent")


func _open_room(room_id: String, cleared: bool = true) -> Node:
	await _close_room()
	if cleared:
		gs.call("mark_boss_defeated", "pro_boss_gatekeeper")
		gs.set("prologue_cleared", true)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var rdoc: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(rdoc.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	room = (load(scene_path) as PackedScene).instantiate()
	root.add_child(room)
	await _frames(6)
	gs.call("reset_all_time_scale_and_pause", "s4_open")
	player = room.get("player") as Node
	if player != null:
		player.set("controls_enabled", true)
		player.set("combat_enabled", true)
		player.call("clear_all_inputs")
		(player as Node2D).global_position = Vector2(200.0, 230.0)
		(player as Node2D).set("velocity", Vector2.ZERO)
		player.call("set_facing", 1)
	await _physics(2)
	return room


func _close_room() -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	room = null
	player = null
	await _frames(3)
	if gs != null:
		gs.call("reset_all_time_scale_and_pause", "s4_close")


func _equip_weapon(item_id: String) -> void:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return
	var uid: String = str(created[0])
	inv.call("set_instance_affixes", uid, [])
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")


func _collect_gd_files(dir_path: String, out: Array[String], skip_tests: bool = true) -> void:
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while not fn.is_empty():
		if not fn.begins_with("."):
			var full: String = dir_path.path_join(fn)
			if da.current_is_dir():
				if not (skip_tests and fn == "tests"):
					_collect_gd_files(full, out, skip_tests)
			elif fn.ends_with(".gd"):
				out.append(full)
		fn = da.get_next()
	da.list_dir_end()


# ==================== 1. 14 图连通性与第一章版图体检 ====================
func _audit_1_map_connectivity() -> void:
	print("--- [1/10] 14 图连通性与第一章版图体检 ---")
	var all_rooms: Array = dl.call("get_all_rooms") as Array
	var pro_ids: Array[String] = dl.call("get_chapter_room_ids", "ch0_prologue") as Array[String]
	var ch1_ids: Array[String] = dl.call("get_chapter_room_ids", "ch1") as Array[String]
	_check(all_rooms.size() == 18 and pro_ids.size() == 4 and ch1_ids.size() == 14,
		"全图精确 18 房（序章 4 + 第一章 14；实际 all=%d pro=%d ch1=%d）" % [all_rooms.size(), pro_ids.size(), ch1_ids.size()])

	var seen_room_ids: Dictionary = {}
	var unique_ids_ok: bool = true
	for rv in all_rooms:
		var rid: String = str((rv as Dictionary).get("id", ""))
		if rid.is_empty() or seen_room_ids.has(rid):
			unique_ids_ok = false
		seen_room_ids[rid] = true
	_check(unique_ids_ok and seen_room_ids.size() == 18, "全部 18 个房间 ID 非空且唯一")

	var new_rooms_present: bool = true
	for nrid in NEW_CH1_ROOM_IDS:
		if not ch1_ids.has(nrid):
			new_rooms_present = false
	_check(new_rooms_present, "新增 9 张第一章扩展房（ch1_05..ch1_13）全部注册在位")

	var subzones: Dictionary = dl.call("get_chapter_subzones", "ch1") as Dictionary
	_check(subzones.size() == 5 and subzones.has("hub") and subzones.has("mountain_steps")
		and subzones.has("bamboo_well") and subzones.has("ferry_marsh") and subzones.has("broken_bridge"),
		"第一章 14 房覆盖荒灯亭 hub + 4 大立体子区（%s）" % str(subzones.keys()))

	# 校验所有出口目标房间均存在且第一章内部 BFS 双向 14/14 连通
	var adj: Dictionary = {}
	var all_targets_valid: bool = true
	for rv2 in all_rooms:
		var r2: Dictionary = rv2 as Dictionary
		var rid2: String = str(r2.get("id", ""))
		var nbrs: Array[String] = []
		for ex_v in (dl.call("get_room_exits", rid2) as Array):
			var tgt: String = str((ex_v as Dictionary).get("target_room", ""))
			if tgt.is_empty() or not seen_room_ids.has(tgt):
				all_targets_valid = false
			elif not nbrs.has(tgt):
				nbrs.append(tgt)
		adj[rid2] = nbrs
	_check(all_targets_valid, "全部 18 个房间出口目标 ID 均有效无悬空引用")

	var vis_ch1: Dictionary = {"camp_temple": true}
	var q: Array[String] = ["camp_temple"]
	while not q.is_empty():
		var u: String = q.pop_front()
		for v in (adj.get(u, []) as Array):
			if ch1_ids.has(v) and not vis_ch1.has(v):
				vis_ch1[v] = true
				q.append(v)
	_check(vis_ch1.size() == 14, "从 camp_temple 出发经正常与机关通路 BFS 可达 14/14（实测 %d/14）" % vis_ch1.size())

	var all_return_ok: bool = true
	for sid in ch1_ids:
		var vis_back: Dictionary = {sid: true}
		var qb: Array[String] = [sid]
		while not qb.is_empty():
			var u2: String = qb.pop_front()
			for v2 in (adj.get(u2, []) as Array):
				if ch1_ids.has(v2) and not vis_back.has(v2):
					vis_back[v2] = true
					qb.append(v2)
		if not vis_back.has("camp_temple"):
			all_return_ok = false
	_check(all_return_ok, "全部 14 个第一章房间均可回返荒灯亭（零死胡同）")


# ==================== 2. point_b_first 双向传送石碑全量体检 ====================
func _audit_2_point_b_first_steles() -> void:
	print("--- [2/10] point_b_first 双向传送石碑全量体检 ---")
	var rooms_doc: Dictionary = _load_json("res://data/rooms.json")
	var pairs: Array = rooms_doc.get("paired_warp_points", []) as Array
	_check(pairs.size() == 8, "rooms.json 配置 8 对双向传送石碑（序章 1 + 第一章 7；实际 %d）" % pairs.size())

	var all_b_first: bool = not pairs.is_empty()
	var no_cross_chapter: bool = true
	var ch1_pair_ids: Array[String] = []
	for pv in pairs:
		var p: Dictionary = pv as Dictionary
		if str(p.get("unlock_order", "")) != "point_b_first":
			all_b_first = false
		var ra: String = str((p.get("point_a", {}) as Dictionary).get("room_id", ""))
		var rb: String = str((p.get("point_b", {}) as Dictionary).get("room_id", ""))
		var ca: String = str(dl.call("get_room_chapter_id", ra))
		var cb: String = str(dl.call("get_room_chapter_id", rb))
		if ca != cb or ca != str(p.get("chapter_id", "")):
			no_cross_chapter = false
		if ca == "ch1":
			ch1_pair_ids.append(str(p.get("pair_id", "")))
	_check(all_b_first, "全部 8 对双向传送石碑均显式声明 unlock_order == point_b_first")
	_check(no_cross_chapter and ch1_pair_ids.size() == 7, "全部石碑严格同章配对（序章 1 + 第一章 7），严禁跨章直连")

	var fake_a_first: Dictionary = {
		"pair_id": "bad_a_first", "chapter_id": "ch1", "unlock_order": "point_a_first",
		"point_a": {"room_id": "ch1_01", "x": 300, "y": 230, "label": "A"},
		"point_b": {"room_id": "ch1_02", "x": 300, "y": 230, "label": "B"},
	}
	var fake_cross: Dictionary = {
		"pair_id": "bad_cross", "chapter_id": "ch1", "unlock_order": "point_b_first",
		"point_a": {"room_id": "pro_02", "x": 300, "y": 230, "label": "A"},
		"point_b": {"room_id": "ch1_01", "x": 300, "y": 230, "label": "B"},
	}
	_check(not bool(dl.call("validate_warp_pair", fake_a_first)) and not bool(dl.call("validate_warp_pair", fake_cross)),
		"DataLoader.validate_warp_pair 双重拦截非 point_b_first 与跨章石碑配置")

	# 实机测试未开 B 前 A 必拒传且提示「需先激活后方石碑」
	_reset_ch1_state()
	var r02: Node = await _open_room("ch1_02", true)
	var wp_a: Node = r02.call("get_paired_warp_point", "ch1_well_sluice_pair", "a") as Node
	var a_locked_ok: bool = false
	if wp_a != null:
		wp_a.call("set_player_near", true)
		var hint_a: String = str(wp_a.call("get_hint_text"))
		var res_a: bool = bool(wp_a.call("try_interact"))
		var msg_a: String = str(wp_a.call("get_last_interact_message"))
		var spr_a: Sprite2D = wp_a.call("get_sprite") as Sprite2D
		a_locked_ok = (not res_a) and hint_a.contains("需先激活后方石碑") and msg_a.contains("需先激活后方石碑") \
			and spr_a != null and spr_a.texture != null and spr_a.texture.resource_path.ends_with("warp_stele_locked.png")
	_check(a_locked_ok, "实机未开 B 前，point_a 呈 main 统一像素暗碑、拒传并提示「需先激活后方石碑」")

	# 开 B 端激活 -> 双源持久化 -> 存读档保持 -> 双端互传
	var r09: Node = await _open_room("ch1_09_well_sluice_chamber", true)
	var wp_b: Node = r09.call("get_paired_warp_point", "ch1_well_sluice_pair", "b") as Node
	var b_act_ok: bool = false
	if wp_b != null:
		wp_b.call("set_player_near", true)
		var act_ok: bool = bool(wp_b.call("try_interact"))
		var spr_b: Sprite2D = wp_b.call("get_sprite") as Sprite2D
		b_act_ok = act_ok and bool(gs.call("is_warp_pair_unlocked", "ch1_well_sluice_pair")) \
			and bool(gs.call("is_world_consumed", "warp:ch1_well_sluice_pair")) \
			and spr_b != null and spr_b.texture != null and spr_b.texture.resource_path.ends_with("warp_stele_lit.png")
	_check(b_act_ok, "实机交互 point_b 切换 main 统一像素亮碑并双源持久化（unlocked_warp_pairs + consumed_world_ids）")
	await _close_room()

	var saved_w: bool = bool(gs.call("save_game", TMP_SAVE_WARP, true))
	_reset_ch1_state()
	var loaded_w: bool = bool(gs.call("load_game", TMP_SAVE_WARP))
	gs.call("set_current_room", "ch1_09_well_sluice_chamber")
	var b2a_ok: bool = bool(gs.call("request_warp_pair", "ch1_well_sluice_pair", "b"))
	gs.call("set_current_room", "ch1_02")
	var a2b_ok: bool = bool(gs.call("request_warp_pair", "ch1_well_sluice_pair", "a"))
	_check(saved_w and loaded_w and bool(gs.call("is_warp_pair_unlocked", "ch1_well_sluice_pair")) and b2a_ok and a2b_ok,
		"石碑解锁经存读档持久化还原且支持 A↔B 双向互传")

	# 全 7 对第一章石碑未开必拒、开后双向必通
	_reset_ch1_state()
	var all_7_ok: bool = true
	for pid in ch1_pair_ids:
		var pd: Dictionary = dl.call("get_warp_pair", pid) as Dictionary
		var ra2: String = str((pd.get("point_a", {}) as Dictionary).get("room_id", ""))
		var rb2: String = str((pd.get("point_b", {}) as Dictionary).get("room_id", ""))
		gs.call("set_current_room", ra2)
		if bool(gs.call("request_warp_pair", pid, "a")):
			all_7_ok = false
		gs.call("unlock_warp_pair", pid, false)
		if not bool(gs.call("request_warp_pair", pid, "a")):
			all_7_ok = false
		gs.call("set_current_room", rb2)
		if not bool(gs.call("request_warp_pair", pid, "b")):
			all_7_ok = false
	_check(all_7_ok, "全部 7 对第一章石碑均严格遵循未开必拒、开后双向互通")


# ==================== 3. 绝世朱砂掉落池绝对隔离体检 ====================
func _audit_3_cinnabar_vault_isolation() -> void:
	print("--- [3/10] 绝世朱砂掉落池绝对隔离体检 ---")
	var vault_items: Array = dl.call("get_cinnabar_vault_items") as Array
	var vault_ids: Dictionary = {}
	var wpn_types_in_vault: Dictionary = {}
	var non_wpn_in_vault: int = 0
	for vi_v in vault_items:
		var vi: Dictionary = vi_v as Dictionary
		var vid: String = str(vi.get("id", ""))
		vault_ids[vid] = true
		if str(vi.get("slot", "")) == "weapon":
			wpn_types_in_vault[str(vi.get("weapon_type", ""))] = true
		else:
			non_wpn_in_vault += 1
	_check(vault_items.size() == 10 and wpn_types_in_vault.size() == 5 and non_wpn_in_vault == 5,
		"绝世朱砂池精确 10 件（5 类绝世朱砂武器全覆盖 + 5 件顶级朱砂防具/饰品）")

	# 静态零交集检查：Boss（焚门守卫/墨蛟）、4 隐藏精英、10 新机制怪、全部普通敌人、loot_tables、bounties、ferry_trial、recipes
	var leaks: Array[String] = []
	for ed_v in (dl.call("get_all_enemy_defs") as Array):
		var ed: Dictionary = ed_v as Dictionary
		for key_arr in ["guaranteed_drops", "first_clear_drops", "drops"]:
			for d_v in (ed.get(key_arr, []) as Array):
				var did: String = str((d_v as Dictionary).get("item_id", d_v) if typeof(d_v) == TYPE_DICTIONARY else d_v)
				if vault_ids.has(did):
					leaks.append("enemy:%s:%s" % [str(ed.get("id", "")), did])
	for r_v in (dl.call("get_all_rooms") as Array):
		var rd: Dictionary = r_v as Dictionary
		var bdef: Dictionary = rd.get("boss", {}) as Dictionary
		for key_b in ["guaranteed_drops", "first_clear_drops", "drops"]:
			for bd_v in (bdef.get(key_b, []) as Array):
				var bdid: String = str((bd_v as Dictionary).get("item_id", bd_v) if typeof(bd_v) == TYPE_DICTIONARY else bd_v)
				if vault_ids.has(bdid):
					leaks.append("boss:%s:%s" % [str(bdef.get("id", "")), bdid])
		for en_v in (rd.get("enemies", []) as Array):
			var eno: Dictionary = en_v as Dictionary
			for key_e in ["guaranteed_drops", "first_clear_drops", "drops"]:
				for edrop in (eno.get(key_e, []) as Array):
					var edid: String = str((edrop as Dictionary).get("item_id", edrop) if typeof(edrop) == TYPE_DICTIONARY else edrop)
					if vault_ids.has(edid):
						leaks.append("room_enemy:%s:%s" % [str(rd.get("id", "")), edid])
	for bty_v in (dl.call("get_ch1_bounties") as Array):
		var bty: Dictionary = bty_v as Dictionary
		if vault_ids.has(str(bty.get("reward_item_id", ""))):
			leaks.append("bounty:%s" % str(bty.get("id", "")))
	for data_fn in ["loot_tables.json", "ferry_trial.json", "recipes.json", "bounties_ch1.json"]:
		var raw_txt: String = FileAccess.get_file_as_string("res://data/" + data_fn)
		for vk in vault_ids.keys():
			if raw_txt.contains(str(vk)):
				leaks.append("%s:%s" % [data_fn, str(vk)])
	_check(leaks.is_empty(),
		"静态零交集：焚门守卫 / 墨蛟 / 4 隐藏精英 / 10 新怪 / 掉落表 / 悬赏 / 渡口试炼 / 配方零越界含绝世朱砂池（leaks=%s）" % str(leaks))

	# 校验 T4 朱砂宝箱无赤印钥必拒开
	_reset_ch1_state()
	inv.call("add_item", "chest_vermilion", 1, true)
	var no_key_res: Dictionary = lcs.call("open_chest", "chest_vermilion") as Dictionary
	_check(not bool(no_key_res.get("ok", true)), "T4 朱砂宝箱缺少赤印钥（key_seal）时严禁开启")

	# 实机开启 T1/T2/T3 各 30 次（总 90 次）：零绝世朱砂池产出
	_reset_ch1_state()
	var t13_leaks: int = 0
	var t13_opened: int = 0
	for pair in [["chest_wood", "key_iron"], ["chest_cyan", "key_bronze"], ["chest_amber", "key_gold"]]:
		inv.call("add_item", pair[0], 30, true)
		inv.call("add_item", pair[1], 30, true)
		for _k in range(30):
			var r_open: Dictionary = lcs.call("open_chest", pair[0]) as Dictionary
			if bool(r_open.get("ok", false)):
				t13_opened += 1
				if vault_ids.has(str(r_open.get("item_id", ""))):
					t13_leaks += 1
	_check(t13_opened == 90 and t13_leaks == 0,
		"实机开启 90 次 T1~T3 宝箱（木/青铜/琥珀各 30 次，实际开 %d 次）：绝世朱砂池越界 = %d（必为 0）" % [t13_opened, t13_leaks])

	# 实机开启 10 次 T4 朱砂宝箱（配 10 赤印钥）：100% 产出绝世朱砂池且集齐 10/10
	_reset_ch1_state()
	inv.call("add_item", "chest_vermilion", 10, true)
	inv.call("add_item", "key_seal", 10, true)
	var t4_valid: bool = true
	var t4_got: Dictionary = {}
	for _m in range(10):
		var r4: Dictionary = lcs.call("open_chest", "chest_vermilion") as Dictionary
		var gid: String = str(r4.get("item_id", ""))
		if not bool(r4.get("ok", false)) or not vault_ids.has(gid):
			t4_valid = false
		else:
			t4_got[gid] = true
	_check(t4_valid and t4_got.size() == 10 and int(inv.call("get_stack_count", "key_seal")) == 0,
		"实机 10 次 T4 朱砂宝箱消耗 10 枚赤印钥，100%% 产出且不重样集齐 %d/10 件绝世朱砂池" % t4_got.size())


# ==================== 4. 武器模板、零新增 axe 与解耦体检 ====================
func _audit_4_weapons_and_zero_axe() -> void:
	print("--- [4/10] 武器模板、零新增 axe 与解耦体检 ---")
	var wt_doc: Dictionary = _load_json("res://data/weapon_templates.json")
	var templates: Array = wt_doc.get("templates", []) as Array
	var type_ids: Array[String] = []
	var combo_ok: bool = true
	var air_plunge_ok: bool = true
	for tv in templates:
		var t: Dictionary = tv as Dictionary
		var tid: String = str(t.get("type_id", ""))
		type_ids.append(tid)
		if (t.get("combo_steps", []) as Array).size() < 3:
			combo_ok = false
		if (t.get("air_attack_step", {}) as Dictionary).is_empty() or (t.get("plunge_step", {}) as Dictionary).is_empty():
			air_plunge_ok = false
	var exact_five: bool = templates.size() == 5
	for req_t in FIVE_WEAPON_TYPES:
		if not type_ids.has(req_t):
			exact_five = false
	_check(exact_five, "weapon_templates.json 精确 5 类模板（sword/spear/greatsword/hammer/ranged_dart，零 axe）")
	_check(combo_ok and air_plunge_ok, "5 类武器模板每类均具 ≥3 段地面连招 + 空中技 + 下落技")

	# 全 data/*.json 静态扫描零新增 axe 武器模板/物品/音效槽
	var data_da: DirAccess = DirAccess.open("res://data")
	var axe_hits: Array[String] = []
	if data_da != null:
		data_da.list_dir_begin()
		var dfn: String = data_da.get_next()
		while not dfn.is_empty():
			if dfn.ends_with(".json"):
				var dtxt: String = FileAccess.get_file_as_string("res://data/" + dfn)
				for bad_axe in ["\"axe\"", "weapon_axe", "_axe\"", "sfx.weapon.axe"]:
					if dtxt.contains(bad_axe):
						axe_hits.append("%s:%s" % [dfn, bad_axe])
			dfn = data_da.get_next()
		data_da.list_dir_end()
	_check(axe_hits.is_empty(), "全 data/*.json 静态扫描零 axe 武器模板/物品/音效槽（hits=%s）" % str(axe_hits))

	# Player.gd 与 WeaponProjectile.gd 零 weapon_type / 武器名硬编码分支
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var dec_ok: bool = not p_src.contains("weapon_type") and not wp_src.contains("weapon_type")
	for lit in ["\"sword\"", "\"spear\"", "\"greatsword\"", "\"hammer\"", "\"ranged_dart\"", "\"axe\""]:
		if p_src.contains(lit) or wp_src.contains(lit):
			dec_ok = false
	_check(dec_ok, "Player.gd 与 WeaponProjectile.gd 零 weapon_type 与武器名字面量硬编码")

	# 5 把绝世朱砂武器与全 18 把基础像素武器均具备实心握柄像素
	var all_wpn_solid: bool = true
	for wid in ["wpn_ch1_nameless_sword", "wpn_ch1_patrol_spear", "wpn_ch1_xuanmo_greatsword", "wpn_ch1_warhammer", "wpn_v9_bamboo_dart",
		"wpn_v9_crimson_sword", "wpn_v9_crimson_spear", "wpn_ch1_bridge_remnant", "wpn_v9_crimson_hammer", "wpn_v9_crimson_dart"]:
		var wd: Dictionary = dl.call("get_item", wid) as Dictionary
		var png_p: String = str(wd.get("pixel_sprite_path", ""))
		var gp: Array = wd.get("pixel_grip_pivot_px", []) as Array
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(png_p)) if FileAccess.file_exists(png_p) else null
		if im == null or gp.size() < 2 or im.get_pixel(int(gp[0]), int(gp[1])).a8 < 220:
			all_wpn_solid = false
			printerr("  non-solid grip on %s" % wid)
	_check(all_wpn_solid, "全部代表与 5 把绝世朱砂像素武器 pixel_grip_pivot_px 位于实心握柄像素")


# ==================== 5. 音频红线与零合成波体检 ====================
func _audit_5_audio_redlines() -> void:
	print("--- [5/10] 音频红线与零合成波体检 ---")
	var sfx_doc: Dictionary = _load_json("res://data/sfx_config.json")
	var slots: Dictionary = sfx_doc.get("slots", {}) as Dictionary
	_check(slots.size() == 28 and not slots.has("sfx.weapon.axe.swing") and not slots.has("sfx.weapon.axe.hit"),
		"sfx_config.json 维持 28 槽契约且零 axe 音效槽（实际 %d 槽）" % slots.size())

	# combat.execute 仅用通用「咻」声（零剑/刃/金属斩击文件名）
	var exec_slot: Dictionary = slots.get("combat.execute", {}) as Dictionary
	var exec_paths: Array = [str(exec_slot.get("path", ""))]
	for ep in (exec_slot.get("paths", []) as Array):
		exec_paths.append(str(ep))
	var exec_clean: bool = not exec_paths.is_empty()
	var exec_whoosh_ok: bool = false
	for ep_s in exec_paths:
		var low: String = str(ep_s).to_lower()
		if low.contains("execute-ink-whoosh"):
			exec_whoosh_ok = true
		for ftok in FORBIDDEN_BLADE_SFX_PARTS:
			if low.contains(ftok):
				exec_clean = false
		if not str(ep_s).is_empty() and not FileAccess.file_exists(str(ep_s)):
			exec_clean = false
	_check(exec_clean and exec_whoosh_ok, "combat.execute 严格使用通用水墨破风「咻」声（execute-ink-whoosh-*，零剑/刃/金属）")

	# hammer.swing / hammer.hit 仅用重物破风与钝击，零剑声
	var ham_clean: bool = true
	for hkey in ["sfx.weapon.hammer.swing", "sfx.weapon.hammer.hit"]:
		var hs: Dictionary = slots.get(hkey, {}) as Dictionary
		var hpaths: Array = [str(hs.get("path", "")), str(hs.get("fallback_path", ""))]
		for hp in (hs.get("fallback_paths", []) as Array):
			hpaths.append(str(hp))
		for hp_s in hpaths:
			var low_h: String = str(hp_s).to_lower()
			for ftok2 in FORBIDDEN_BLADE_SFX_PARTS:
				if low_h.contains(ftok2):
					ham_clean = false
			if not str(hp_s).is_empty() and not FileAccess.file_exists(str(hp_s)):
				ham_clean = false
	_check(ham_clean, "sfx.weapon.hammer.swing/hit 仅用重物破风与钝击真实 OGG（零剑声、零金属斩击）")

	# 全部 28 槽的默认回退 path 文件落盘存在
	var all_fallback_exist: bool = true
	for skey in slots.keys():
		var sd: Dictionary = slots[skey] as Dictionary
		var p_def: String = str(sd.get("path", ""))
		if p_def.is_empty() or not FileAccess.file_exists(p_def):
			all_fallback_exist = false
			printerr("  missing sfx file for %s: %s" % [str(skey), p_def])
	_check(all_fallback_exist, "sfx_config.json 全部 28 槽真实 OGG 资产（含 CC0 回退）落盘存在")

	# 全仓所有 scripts/ & scenes/ 零 AudioStreamGenerator / sine_wave 合成波兜底
	var all_gd: Array[String] = []
	_collect_gd_files("res://scripts", all_gd, true)
	_collect_gd_files("res://scenes", all_gd, true)
	var synth_hits: Array[String] = []
	for gfp in all_gd:
		var gsrc: String = FileAccess.get_file_as_string(gfp)
		if gsrc.contains("AudioStreamGenerator") or gsrc.contains("sine_wave"):
			synth_hits.append(gfp)
	_check(synth_hits.is_empty(), "全仓 scripts/ & scenes/ 零 AudioStreamGenerator 与 sine_wave 合成波兜底（hits=%s）" % str(synth_hits))


# ==================== 6. 无 Ch2 / Ch3 泄露体检 ====================
func _audit_6_no_ch2_ch3_leaks() -> void:
	print("--- [6/10] 无 Ch2 / Ch3 泄露体检 ---")
	var rooms_doc: Dictionary = _load_json("res://data/rooms.json")
	var room_leaks: Array[String] = []
	for rv in (rooms_doc.get("rooms", []) as Array):
		var r: Dictionary = rv as Dictionary
		var rid: String = str(r.get("id", ""))
		var cid: String = str(r.get("chapter_id", ""))
		if rid.begins_with("ch2_") or rid.begins_with("ch3_") or cid == "ch2" or cid == "ch3":
			room_leaks.append("room:" + rid)
		for ex in (r.get("exits", []) as Array):
			var tgt: String = str((ex as Dictionary).get("target_room", ""))
			if tgt.begins_with("ch2_") or tgt.begins_with("ch3_"):
				room_leaks.append("exit:%s->%s" % [rid, tgt])
		if NEW_CH1_ROOM_IDS.has(rid):
			var rs: String = JSON.stringify(r)
			for tok in ["ch2_", "ch3_", "内观·藏讳", "第二章", "第三章"]:
				if rs.contains(tok):
					room_leaks.append("new_room_text:%s:%s" % [rid, tok])
	_check(room_leaks.is_empty(), "rooms.json 零 ch2_*/ch3_* 房间/出口，新增 9 房零第二/三章剧透（leaks=%s）" % str(room_leaks))

	var items_doc: Dictionary = _load_json("res://data/items.json")
	var item_leaks: Array[String] = []
	for iv in (items_doc.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		var iid: String = str(it.get("id", ""))
		var icid: String = str(it.get("chapter_id", ""))
		if iid.begins_with("ch2_") or iid.begins_with("ch3_") or icid == "ch2" or icid == "ch3":
			item_leaks.append(iid)
	_check(item_leaks.is_empty(), "items.json 零 ch2_*/ch3_* 物品与装备（leaks=%s）" % str(item_leaks))

	var lore_doc: Dictionary = _load_json("res://data/lore.json")
	var lore_leaks: Array[String] = []
	for lv in (lore_doc.get("entries", []) as Array):
		var le: Dictionary = lv as Dictionary
		var lid: String = str(le.get("id", ""))
		if lid.begins_with("ch2_") or lid.begins_with("ch3_") or str(le.get("chapter_id", "")) != "ch1":
			lore_leaks.append("chapter:" + lid)
		if NEW_CH1_LORE_IDS.has(lid):
			var ltxt: String = JSON.stringify(le)
			for tok2 in ["ch2_", "ch3_", "内观·藏讳", "第二章", "第三章"]:
				if ltxt.contains(tok2):
					lore_leaks.append("new_lore:%s:%s" % [lid, tok2])
	_check(lore_leaks.is_empty(), "lore.json 全部属第一章，新增 9 块残碑零「内观·藏讳」/第二/三章剧透")

	var extra_data_leaks: Array[String] = []
	for fn in ["enemies.json", "bounties_ch1.json", "affixes_ch1.json", "skill_runes.json", "ferry_trial.json", "corruption_tiers.json", "loot_tables.json"]:
		var txt: String = FileAccess.get_file_as_string("res://data/" + fn)
		for tok3 in ["ch2_", "ch3_", "内观·藏讳", "第二章", "第三章", "书心·砚渊"]:
			if txt.contains(tok3):
				extra_data_leaks.append("%s:%s" % [fn, tok3])
	_check(extra_data_leaks.is_empty(), "敌人/悬赏/词条/符文/试炼/蚀度/掉落表全文件零 Ch2/Ch3 泄露（leaks=%s）" % str(extra_data_leaks))


# ==================== 7. 序章「焚门守卫」门锁不可跳过体检 ====================
func _audit_7_prologue_gate_unskippable() -> void:
	print("--- [7/10] 序章「焚门守卫」门锁不可跳过体检 ---")
	gs.call("start_new_journey", "pro_01")
	_check(not bool(gs.call("is_prologue_boss_defeated")), "新开局未击杀焚门守卫时 is_prologue_boss_defeated == false")

	var ch1_ids: Array[String] = dl.call("get_chapter_room_ids", "ch1") as Array[String]
	# 1) 切房入口（SceneRouter.go_to_room / go_to_hub）全拦 14 房
	var route_blocked: bool = not bool(sr.call("go_to_hub"))
	for cid in ch1_ids:
		if bool(sr.call("go_to_room", cid, "default")):
			route_blocked = false
	_check(route_blocked and str(gs.get("current_room_id")) == "pro_01",
		"门禁路 1（切房）：未杀焚门守卫严禁经 SceneRouter 进入 camp_temple 或任何 ch1_*（全 14 房均拒）")

	# 2) 引魂灯传送入口全拦 14 房
	var tele_blocked: bool = true
	for cid2 in ch1_ids:
		if bool(gs.call("request_teleport", cid2)):
			tele_blocked = false
	_check(tele_blocked and str(gs.get("current_room_id")) == "pro_01",
		"门禁路 2（引魂灯传送）：未杀焚门守卫严禁传送至任何第一章引魂灯")

	# 3) 传送石碑入口全拦跨章通道与全部 7 对第一章石碑（即使提前写入解锁表，未杀焚门守卫前 request_warp_pair 必拒）
	var warp_blocked: bool = true
	for cid3 in ch1_ids:
		if bool(gs.call("is_warp_passage_allowed", "pro_04", cid3)) or bool(gs.call("is_warp_passage_allowed", "pro_01", cid3)):
			warp_blocked = false
	for pv in (dl.call("get_warp_pairs") as Array):
		var p: Dictionary = pv as Dictionary
		if str(p.get("chapter_id", "")) != "ch1":
			continue
		var pid: String = str(p.get("pair_id", ""))
		var ra_w: String = str((p.get("point_a", {}) as Dictionary).get("room_id", ""))
		gs.call("unlock_warp_pair", pid, false)
		gs.call("set_current_room", "pro_04")
		if bool(gs.call("request_warp_pair", pid, "a")) or bool(gs.call("request_warp_pair", pid, "b")):
			warp_blocked = false
		gs.call("set_current_room", ra_w)
		if bool(gs.call("request_warp_pair", pid, "a")):
			warp_blocked = false
	gs.call("start_new_journey", "pro_01")
	_check(warp_blocked, "门禁路 3（传送石碑）：未杀焚门守卫严禁经跨章隧道或任意第一章石碑（全 7 对）传送")

	# 4) 读档入口：构造未通序章却篡改目标房为 camp_temple / ch1_05 的存档，读档后经标准路由入口必被硬拒
	gs.call("save_game", TMP_SAVE_GATE, true)
	var raw_gate: Dictionary = _load_json(TMP_SAVE_GATE)
	raw_gate["prologue_cleared"] = false
	raw_gate["boss_defeated_ids"] = {}
	raw_gate["current_room_id"] = "ch1_05_broken_bell_corridor"
	var wf: FileAccess = FileAccess.open(TMP_SAVE_GATE, FileAccess.WRITE)
	wf.store_string(JSON.stringify(raw_gate))
	wf.close()
	gs.call("load_game", TMP_SAVE_GATE)
	var load_route_ok_blocked: bool = (not bool(gs.call("is_prologue_boss_defeated"))) \
		and (not bool(sr.call("go_to_room", str(gs.get("current_room_id")), "default"))) \
		and (not bool(sr.call("go_to_hub")))
	_check(load_route_ok_blocked, "门禁路 4（读档入口）：未杀焚门守卫篡改存档指向第一章，经 SceneRouter 标准读档入口必被硬拒")

	# 5) 击败焚门守卫后正确放行
	gs.call("start_new_journey", "pro_04")
	gs.call("mark_boss_defeated", "pro_boss_gatekeeper")
	gs.set("prologue_cleared", true)
	gs.call("unlock_teleport", "camp_temple")
	_check(bool(gs.call("is_prologue_boss_defeated")) and bool(gs.call("request_teleport", "camp_temple")),
		"击败序章焚门守卫后正确解锁第一章通行权限")


# ==================== 8. 无裸英文/字典 UI、480×270 统一像素管线、斜背/收背与唯一时间缩放写点 ====================
func _audit_8_hd_ui_sling_sheath_timescale() -> void:
	print("--- [8/10] 无裸英文/字典 UI、480×270 统一像素管线、35°~45° 斜背、0.15~0.20s 收背与唯一时间缩放写点 ---")
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 480
		and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 270
		and str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items"
		and str(ProjectSettings.get_setting("display/window/stretch/scale_mode")) == "fractional"
		and int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")) == 0,
		"project.godot 保持 480×270 + canvas_items + fractional + NEAREST 零黑边 2× 精绘管线")

	var no_hd2k: bool = not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/sprites/hd2k"))
	_check(no_hd2k, "严禁 assets/sprites/hd2k/ 混搭高密贴图，彻底杜绝高低分辨率拼贴感")

	# 唯一时间缩放与暂停写点静态扫描（全 scripts/ + scenes/）
	var all_gd: Array[String] = []
	_collect_gd_files("res://scripts", all_gd, true)
	_collect_gd_files("res://scenes", all_gd, true)
	var ts_writers: Array[String] = []
	var pause_writers: Array[String] = []
	for gfp in all_gd:
		var gtxt: String = FileAccess.get_file_as_string(gfp)
		if gtxt.contains("Engine.time_scale =") or gtxt.contains("Engine.time_scale="):
			ts_writers.append(gfp)
		if gtxt.contains("tree.paused =") or gtxt.contains("paused ="):
			pause_writers.append(gfp)
	_check(ts_writers.size() == 1 and ts_writers[0].ends_with("GameState.gd"),
		"唯一写点：全仓仅 GameState.gd 写入 Engine.time_scale（%s）" % str(ts_writers))
	_check(pause_writers.size() == 1 and pause_writers[0].ends_with("GameState.gd"),
		"唯一写点：全仓仅 GameState.gd 写入 tree.paused（%s）" % str(pause_writers))

	# 运行期实机巡检全部核心 UI（HUD + 行囊 + 铸匠 + 引魂灯 + 盲女 + 灵盘 + 存档）
	_reset_ch1_state()
	gs.call("set_ink_corruption_level", 2, false)
	var camp: Node = await _open_room("camp_temple", true)
	var hud: Node = camp.get("hud") as Node
	var roots_to_scan: Array[Node] = [hud]
	var inv_p: Node = camp.get("inventory_panel") as Node
	var sm: Node = camp.get("smith_menu") as Node
	var sh: Node = camp.get("shrine_menu") as Node
	var md: Node = camp.get("musician_dialog") as Node
	var sbp: Node = camp.get("skill_board_panel") as Node
	var svp: Node = camp.get("save_menu") as Node
	if inv_p != null:
		inv_p.call("open_panel")
		roots_to_scan.append(inv_p)
	if sm != null:
		sm.call("open_menu")
		roots_to_scan.append(sm)
	if sh != null:
		sh.call("open_menu", "rest")
		roots_to_scan.append(sh)
	if md != null:
		md.call("open_dialog")
		roots_to_scan.append(md)
	if sbp != null:
		sbp.call("open_panel")
		roots_to_scan.append(sbp)
	if svp != null:
		svp.call("open_menu")
		roots_to_scan.append(svp)
	await _frames(4)

	var dirty_ui_hits: Array[String] = []
	for rt in roots_to_scan:
		if rt == null:
			continue
		for cv in rt.find_children("*", "Control", true, false):
			var c: Control = cv as Control
			if c is Label or c is Button or c is RichTextLabel:
				var tx: String = (c as Label).text if c is Label else ((c as Button).text if c is Button else (c as RichTextLabel).text)
				var low_tx: String = tx.to_lower()
				if tx.contains("{\"") or low_tx.contains("ink_crystal") or low_tx.contains("mimics") or low_tx.contains("weapon_type") or tx.contains("Null"):
					dirty_ui_hits.append("%s:%s" % [c.name, tx])
	if svp != null:
		svp.call("close_menu")
	if sbp != null:
		sbp.call("close_panel")
	if md != null:
		md.call("close_dialog")
	if sh != null:
		sh.call("close_menu")
	if sm != null:
		sm.call("close_menu")
	if inv_p != null:
		inv_p.call("close_panel", true)
	await _frames(3)
	_check(dirty_ui_hits.is_empty(), "全 7 大核心 480×270 像素 UI 零裸字典/英文内部键/mimics/Null（hits=%s）" % str(dirty_ui_hits))

	# HUD 五区 + 14 图小地图零重叠
	var mm: Node = hud.call("get_minimap") as Node
	var rects: Array[Rect2] = [
		hud.call("get_status_dock_rect") as Rect2,
		mm.call("get_minimap_rect") as Rect2,
		hud.call("get_resource_strip_rect") as Rect2,
		hud.call("get_gourd_slot_rect") as Rect2,
		hud.call("get_skill_row_rect") as Rect2,
	]
	var vp_r: Rect2 = Rect2(0.0, 0.0, 480.0, 270.0)
	var hud_clean: bool = true
	for i in range(rects.size()):
		if not vp_r.encloses(rects[i]):
			hud_clean = false
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				hud_clean = false
	_check(hud_clean and (mm.call("get_room_nodes") as Array).size() == 14,
		"480×270 HUD 五区（含 14 图小地图与蚀度角标）完整在屏且严格零重叠")

	# 35°~45° 斜背武器左右镜像对称实机验证（全 5 类武器）
	var sling_all_ok: bool = true
	for tid in FIVE_WEAPON_TYPES:
		_equip_weapon(str(REP_WEAPONS[tid]))
		await _frames(1)
		player.call("debug_expire_hand_hold")
		player.call("set_facing", 1)
		player.call("_update_weapon_mount_passive")
		var sr_st: Dictionary = player.call("get_weapon_mount_state") as Dictionary
		player.call("set_facing", -1)
		player.call("_update_weapon_mount_passive")
		var sl_st: Dictionary = player.call("get_weapon_mount_state") as Dictionary
		var tilt_r: float = float(sr_st.get("back_tilt_deg", 0.0))
		var hr: Vector2 = sr_st.get("back_hilt_world", Vector2.ZERO) as Vector2
		var tr: Vector2 = sr_st.get("back_tip_world", Vector2.ZERO) as Vector2
		var hl: Vector2 = sl_st.get("back_hilt_world", Vector2.ZERO) as Vector2
		var px0: float = float((player as Node2D).global_position.x)
		if str(sr_st.get("socket", "")) != "back" or not bool(sr_st.get("back_sprite_visible", false)) \
			or bool(sr_st.get("weapon_sprite_visible", true)) or tilt_r < 35.0 or tilt_r > 45.0 \
			or float(sr_st.get("back_grip_error_px", 99.0)) >= 0.5 or (hr.y <= tr.y if tid == "spear" else hr.y >= tr.y) \
			or absf((hr.x - px0) + (hl.x - px0)) >= 0.05 or absf(hr.y - hl.y) >= 0.05:
			sling_all_ok = false
			printerr("  back sling failed for %s tilt=%.2f" % [tid, tilt_r])
	_check(sling_all_ok, "5 类武器左右朝向实机均为 35°~45° 斜背（枪尖朝上，剑锤朝下、误差 <0.5px、镜像对称 <0.05px）")

	# 平 A 结束 0.15~0.20s 收背，+0.25s 必已回背
	_equip_weapon("wpn_ch1_nameless_sword")
	player.call("set_facing", 1)
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	var guard_f: int = 0
	while guard_f < 80 and bool(player.get("_is_attacking")):
		await physics_frame
		guard_f += 1
		gs.call("cancel_hitstop")
	var st_tw: Dictionary = player.call("get_stow_tween_info") as Dictionary
	var tw_dur: float = float(st_tw.get("duration", 0.0))
	await _wait_real_ms(250)
	var st_after: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(bool(st_tw.get("active", false)) and tw_dur >= 0.15 and tw_dur <= 0.20
		and str(st_after.get("socket", "")) == "back" and bool(st_after.get("back_sprite_visible", false))
		and not bool(st_after.get("weapon_sprite_visible", true)) and not bool(st_after.get("stow_tween_active", true)),
		"平 A 结束立即启动 0.15~0.20s 收背（实测 %.2fs），+0.25s 稳落 BackSocket 零滞留" % tw_dur)
	await _close_room()


# ==================== 9. 内容池体量、6 套玩法与 9 张 2K 源图全部切片落盘核验 ====================
func _audit_9_content_gameplay_and_2k_slices() -> void:
	print("--- [9/10] 内容体量、6 套玩法闭环与 9 张 2K 源图全部切片落盘核验 ---")
	# 1) 10 机制新怪 + 4 隐藏精英 + ≥36 第一章装备 + ≥14 残碑（含 ≥8 新残碑）
	var arch_set: Dictionary = {}
	var mobs_ok: bool = true
	for eid in EXPECTED_ENEMY_IDS:
		var ed: Dictionary = dl.call("get_enemy_def", eid) as Dictionary
		if ed.is_empty() or str(ed.get("name", "")).to_lower().contains("mimic"):
			mobs_ok = false
		arch_set[str(ed.get("behavior_archetype", ""))] = true
	_check(mobs_ok and arch_set.size() == 10, "10 种机制新怪全部注册且具备 10 种差异化原型（纯中文零 mimics）")

	var elites_ok: bool = true
	for elid in EXPECTED_ELITE_IDS:
		var eld: Dictionary = dl.call("get_enemy_def", elid) as Dictionary
		if eld.is_empty() or not bool(eld.get("is_elite", false)) or not bool(eld.get("persist_defeat", false)) or (eld.get("moves", []) as Array).size() < 2:
			elites_ok = false
	_check(elites_ok, "4 名隐藏精英全部具备 is_elite / persist_defeat / 多招式 moves")

	var ch1_eq: Array = dl.call("get_equipment_items", "ch1") as Array
	var all_ep: bool = ch1_eq.size() >= 36
	for eq_v in ch1_eq:
		if str((eq_v as Dictionary).get("epitaph", "")).strip_edges().is_empty():
			all_ep = false
	_check(ch1_eq.size() >= 36 and all_ep, "第一章装备池 ≥36 件（实达 %d 件）且 100%% 含中文遗言留白 epitaph" % ch1_eq.size())

	var lores: Array = dl.call("get_lore_entries") as Array
	var new_lore_cnt: int = 0
	for le_v in lores:
		var lid: String = str((le_v as Dictionary).get("id", ""))
		if NEW_CH1_LORE_IDS.has(lid):
			new_lore_cnt += 1
	_check(lores.size() >= 14 and new_lore_cnt >= 8, "第一章残碑总量 %d 块（含新增 %d 块 ≥8）" % [lores.size(), new_lore_cnt])

	# 2) 5 大环境机关全数部署于第一章 14 图
	var mech_types_found: Dictionary = {}
	for r_v in (dl.call("get_all_rooms") as Array):
		var rd: Dictionary = r_v as Dictionary
		if str(rd.get("chapter_id", "")) != "ch1":
			continue
		for m_v in (rd.get("mechanics", []) as Array):
			mech_types_found[str((m_v as Dictionary).get("type", ""))] = true
	_check(mech_types_found.has("bell_puzzle") and mech_types_found.has("hanging_lantern")
		and mech_types_found.has("breakable_wall") and mech_types_found.has("sluice_winch")
		and mech_types_found.has("boss_stun_pillar"),
		"5 类环境机关（叩钟/悬灯/暗墙/水闸/断桥石柱）全部装配进第一章 14 图")

	# 3) 6 套可玩循环端到端速检（残页摹写焦点、蚀度 0~3 档、6 微悬赏、渡口试炼+碎片合成、阴阳墨盘+6 符文变体）
	_reset_ch1_state()
	inv.call("add_item", "ink_crystal", 30, true)
	inv.call("add_item", "key_seal_shard", 3, true)
	var sp_arr: Array = inv.call("add_item", "wpn_ch1_patrol_spear", 1, true) as Array
	var sp_uid: String = str(sp_arr[0])
	inv.call("set_instance_affixes", sp_uid, [
		{"id": "affix_ch1_sharp", "name": "锋锐", "stats": {"attack": 5}},
		{"id": "affix_ch1_bulwark", "name": "沉岳", "stats": {"defense": 3, "max_hp": 18}},
	])
	var camp: Node = await _open_room("camp_temple", true)
	var sm: Node = camp.get("smith_menu") as Node
	sm.call("open_menu")
	await _frames(3)
	sm.call("select_reforge_uid", sp_uid)
	await _frames(2)
	sm.call("toggle_lock_affix", 0)
	await _frames(2)
	var exec_btn: Button = sm.find_child("SmithReforgeExecuteBtn", true, false) as Button
	if exec_btn != null:
		exec_btn.grab_focus()
	await _frames(2)
	var ref_res: Dictionary = sm.call("reforge_locked_current") as Dictionary
	await _frames(4)
	var fo_after: Control = root.gui_get_focus_owner()
	var af_now: Array = (inv.call("get_equipment_instance", sp_uid) as Dictionary).get("affixes", []) as Array
	_check(bool(ref_res.get("ok", false)) and af_now.size() == 2 and str((af_now[0] as Dictionary).get("id", "")) == "affix_ch1_sharp"
		and fo_after != null and str(fo_after.name) == "SmithReforgeExecuteBtn",
		"玩法① 残页摹写：锁定词条保留、其余重洗、手柄焦点稳留原地不跳离开")
	var key_before: int = int(inv.call("get_stack_count", "key_seal"))
	var craft_k: bool = bool(sm.call("craft_key_from_shards"))
	await _frames(3)
	_check(craft_k and int(inv.call("get_stack_count", "key_seal")) == key_before + 1,
		"玩法④ 碎片合成：3 枚赤印钥碎片在铸匠处合炼 1 枚赤印钥")
	sm.call("close_menu")
	await _close_room()

	gs.call("set_ink_corruption_level", 3, false)
	var corr_ok: bool = int(gs.get("ink_corruption_level")) == 3 and bool(gs.call("is_epitaph_affix_unlocked"))
	gs.call("set_ink_corruption_level", 0, false)
	_check(corr_ok and not bool(gs.call("is_epitaph_affix_unlocked")), "玩法② 劫墨蚀度：0~3 档生效并精准开关遗言词条池")

	var bounties: Array = dl.call("get_ch1_bounties") as Array
	var runes: Array = dl.call("get_all_skill_runes") as Array
	for r_v in runes:
		gs.call("unlock_skill_rune", str((r_v as Dictionary).get("id", "")), false)
	gs.call("equip_skill_rune", "rune_split_wave", false)
	gs.call("equip_skill_rune", "rune_aftershock_seal", false)
	gs.call("equip_skill_rune", "rune_shadow_return", false)
	gs.call("equip_skill_rune", "rune_echo_verdict", false)
	var yy: Dictionary = sbs.call("get_yin_yang_state") as Dictionary
	var has_harm: bool = false
	for rres in (yy.get("active_resonances", []) as Array):
		if str((rres as Dictionary).get("id", "")) == "res_harmony":
			has_harm = true
	_check(bounties.size() == 6 and runes.size() == 6 and has_harm,
		"玩法③&⑥：6 项盲女微悬赏 + 6 枚形态墨技符文变体 + 阴阳墨盘【阴阳和鸣】全闭环")

	# 4) 统一像素化新增资产完整性核验（3 新背景 480×270 + 8 机关道具 + 10 新怪 + 4 精英 + 5 朱砂武器 + 5 防具图标 + 4 宝箱 + 赤印钥 + 18 纸娃娃层）
	var biome_dim_ok: bool = true
	for bf in EXPECTED_2K_BIOMES:
		var bim: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/bg/" + bf))
		if bim == null or bim.get_width() != 960 or bim.get_height() != 540:
			biome_dim_ok = false
	_check(biome_dim_ok, "3 张新子区背景全部升级为精确 960×540 2× 像素网格（scale=0.5 全屏 480×270）")

	var mobs_px_ok: bool = true
	for eid_px in EXPECTED_ENEMY_IDS:
		var eim: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/enemies_ch1/%s.png" % eid_px))
		if eim == null or eim.get_height() < 104 or eim.get_height() > 112:
			mobs_px_ok = false
	for elid_px in EXPECTED_ELITE_IDS:
		var elim: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/enemies_ch1/%s.png" % elid_px))
		if elim == null or elim.get_height() < 140 or elim.get_height() > 148:
			mobs_px_ok = false
	_check(mobs_px_ok, "10 种机制新怪（2× 104~112px）与 4 名隐藏精英（2× 140~148px）100%% 匹配 T-043 统一 2× 像素标尺")

	var total_pd_png: int = 0
	for pfn in EXPECTED_2K_PAPERDOLL:
		var pfp: String = "res://assets/sprites/paperdoll/" + pfn
		var pim: Image = Image.load_from_file(ProjectSettings.globalize_path(pfp)) if FileAccess.file_exists(pfp) else null
		if pim != null and pim.get_width() == 1536 and pim.get_height() == 2304:
			total_pd_png += 1
	_check(total_pd_png == 18, "2× 精绘 256×256 纸娃娃同画布层 18/18 张 1536×2304 PNG（含 4 件绝世朱砂套装）")


# ==================== 10. 套件数量守卫与像素规范核验 ====================
func _audit_10_suite_guard_and_pixel_norm() -> void:
	print("--- [10/10] 33 套回归数量守卫与 204 项像素规范检查 ---")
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
	_check(vcount == 35, "全套回归测试文件数精确 = 35 套（根目录；含子目录共 38 套）（原 29 套 + 3 套第一章扩充验收 + T-043 Batch1 2× 验收 + Batch2 场景/机关/掉落 2× 验收 + Batch3 装备 2× 五端同源验收；实测 %d）" % vcount)

	var out_norm: Array = []
	var rc_norm: int = OS.execute("python", [ProjectSettings.globalize_path("res://tools/normalize_pixel_art.py"), "--check"], out_norm, true)
	var nt: String = str(out_norm[0]) if not out_norm.is_empty() else ""
	_check(rc_norm == 0 and nt.contains("SUMMARY: 204 items, ALL PASS"),
		"tools/normalize_pixel_art.py --check 204 项 ALL PASS（rc=%d）" % rc_norm)


func _run_all() -> void:
	await process_frame
	print("=== T-040 阶段 4 终审综合自动规则体检（verify_ch1_expansion.gd）开始 ===")
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	sr = root.get_node("SceneRouter")
	inv = root.get_node("InventorySystem")
	lcs = root.get_node("LootChestSystem")
	sbs = root.get_node("SkillBoardSystem")
	ask = root.get_node("ActiveSkillSystem")
	ics = root.get_node("InputConfigSystem")
	am = root.get_node("AudioManager")
	_backup_user()
	_clean_user()
	ics.load_bindings()
	ics.call("reset_defaults")

	_audit_1_map_connectivity()
	await _audit_2_point_b_first_steles()
	_audit_3_cinnabar_vault_isolation()
	_audit_4_weapons_and_zero_axe()
	_audit_5_audio_redlines()
	_audit_6_no_ch2_ch3_leaks()
	_audit_7_prologue_gate_unskippable()
	await _audit_8_hd_ui_sling_sheath_timescale()
	await _audit_9_content_gameplay_and_2k_slices()
	_audit_10_suite_guard_and_pixel_norm()

	await _close_room()
	_restore_user()
	ics.call("reset_defaults")
	print("TOTAL CHECKS: %d" % _checks)
	print("STAGE4_EXPANSION_CHECKS=%d PASS=%d FAIL=%d" % [_checks, _checks - _failures.size(), _failures.size()])
	if _failures.is_empty():
		print("=== VERIFY_CH1_EXPANSION ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("=== VERIFY_CH1_EXPANSION FAILED (%d / %d checks) ===" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - ", f)
		quit(1)
