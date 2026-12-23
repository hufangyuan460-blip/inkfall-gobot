extends SceneTree
## 《墨劫》V9.2 / T-033 验收（V9.1 之上）：
## 一、HUD 紧凑暗墨古铜五区（左上状态坞 / 右上贴边小地图+资源小条 / 左下葫芦方槽 / 右下四技能方槽 / 交互提示头顶安全层）
## + ChestRewardPopup 安全位 + 全屏 UI 自动隐藏小地图 + 480×270 视口不重叠；
## 二、5 类武器独立可配置音效（weapon_templates.json sfx_swing_tag/sfx_hit_tag + sfx_config.json 10 槽真实 CC0 回退/热替换 pending_file + Player/WeaponProjectile 统一 AudioManager 配置槽 + 组合音高/±6%/±1.5dB/冷却）；
## 三、全图旧捷径铁门统一替换为同章成对双向「传送石碑」（无 ShortcutGate / 未开 B 锁 A / 开 B 永久双写 / A↔B 双向安全落点+短无敌 / 存档与旧档迁移 / 小地图同步 / 序章内部配对不跨第一章 / 未杀焚门守卫绝不可借石碑提前进第一章）。
## 运行：godot --headless --path . --script res://tests/verify_v9_2_hud_sfx_steles.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const TMP_SAVE: String = "user://inkfall_v9_2_tmp_save.json"
const TMP_OLD_SAVE: String = "user://inkfall_v9_2_old_save.json"
const VIEW_RECT: Rect2 = Rect2(0.0, 0.0, 480.0, 270.0)
const CENTER_SAFE: Rect2 = Rect2(140.0, 60.0, 200.0, 150.0)
const KB: String = "kb_mouse"
const GP: String = "gamepad"
const TYPE_ITEMS: Dictionary = {
	"sword": "wpn_ch1_nameless_sword",
	"spear": "wpn_ch1_patrol_spear",
	"greatsword": "wpn_ch1_xuanmo_greatsword",
	"axe": "wpn_v9_iron_axe",
	"hammer": "wpn_ch1_warhammer",
	"ranged_dart": "wpn_v9_bamboo_dart",
}
const WEAPON_SFX_EXPECT: Dictionary = {
	"sword": {"swing": "sfx.weapon.sword.swing", "hit": "sfx.weapon.sword.hit", "combo": 0.94, "fallback_swing": "swing-light-1.ogg", "fallback_hit": "hit-flesh-1.ogg"},
	"spear": {"swing": "sfx.weapon.spear.swing", "hit": "sfx.weapon.spear.hit", "combo": 1.0, "fallback_swing": "swing-light-1.ogg", "fallback_hit": "hit-flesh-1.ogg"},
	"greatsword": {"swing": "sfx.weapon.greatsword.swing", "hit": "sfx.weapon.greatsword.hit", "combo": 1.0, "fallback_swing": "swing-heavy-1.ogg", "fallback_hit": "hit-heavy-thud-1.ogg"},
	"axe": {"swing": "sfx.weapon.axe.swing", "hit": "sfx.weapon.axe.hit", "combo": 1.0, "fallback_swing": "swing-heavy-1.ogg", "fallback_hit": "hit-heavy-thud-1.ogg"},
	"hammer": {"swing": "sfx.weapon.hammer.swing", "hit": "sfx.weapon.hammer.hit", "combo": 1.0, "fallback_swing": "swing-charge-1.ogg", "fallback_hit": "hit-heavy-thud-1.ogg"},
	"ranged_dart": {"swing": "sfx.weapon.ranged_dart.cast", "hit": "sfx.weapon.ranged_dart.hit", "combo": 1.0, "fallback_swing": "dash-whoosh-1.ogg", "fallback_hit": "hit-flesh-1.ogg"},
}
const LEGACY_CASES: Array = [
	{"legacy": "pro_03_shortcut", "pair": "pro_03_duanbi_pair", "a_room": "pro_02", "b_room": "pro_03", "a_x": 1450.0, "b_x": 1806.0, "chapter": "ch0_prologue"},
	{"legacy": "ch1_01_lamp_shortcut", "pair": "ch1_01_lamp_pair", "a_room": "camp_temple", "b_room": "ch1_01", "a_x": 338.0, "b_x": 1540.0, "chapter": "ch1"},
	{"legacy": "ch1_03_ferry_shortcut", "pair": "ch1_03_ferry_pair", "a_room": "ch1_02", "b_room": "ch1_03", "a_x": 1560.0, "b_x": 1470.0, "chapter": "ch1"},
]

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var am: Node = null
var ask: Node = null
var ics: Node = null
var inv: Node = null
var st: Node = null
var router: Node = null
var st_sfx: Node = null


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


func _wait_real(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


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
	_remove_tmp(TMP_SAVE)
	_remove_tmp(TMP_OLD_SAVE)


func _remove_tmp(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _interact_key() -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.device = 0
	e.keycode = KEY_E
	e.physical_keycode = KEY_E
	e.pressed = true
	return e


func _cancel_stop() -> void:
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0


func _clear_enemies() -> void:
	for e in get_nodes_in_group("enemies"):
		if e != null and is_instance_valid(e):
			(e as Node).queue_free()
	for p in get_nodes_in_group("weapon_projectiles"):
		if p != null and is_instance_valid(p):
			(p as Node).queue_free()
	await _frames(2)


func _open_room(room_id: String, reset: bool = true) -> Node:
	if reset:
		gs.call("start_new_journey")
		gs.call("set_difficulty", "normal", "title")
		gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _frames(4)
	_cancel_stop()
	if st != null:
		st.call("dismiss_all")
	return inst


func _close_room(room_node: Node) -> void:
	if room_node != null and is_instance_valid(room_node) and not room_node.is_queued_for_deletion():
		room_node.queue_free()
	await _frames(3)
	_cancel_stop()
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")


func _wait_transition_done() -> void:
	for _i in range(500):
		if not bool(router.get("is_transitioning")):
			break
		await process_frame
	await _frames(2)


func _ctrl_rect(c: Control) -> Rect2:
	if c == null or not is_instance_valid(c):
		return Rect2()
	var sz: Vector2 = c.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = c.get_combined_minimum_size()
	return Rect2(c.global_position, sz)


func _viewport_screen_of(node: Node2D, room_node: Node) -> Vector2:
	var vp: Viewport = room_node.get_viewport()
	var xf: Transform2D = vp.get_canvas_transform() if vp != null else Transform2D.IDENTITY
	return xf * node.global_position


func _player_body_screen_rect(player_node: Node, room_node: Node) -> Rect2:
	var vp: Viewport = room_node.get_viewport()
	var xf: Transform2D = vp.get_canvas_transform() if vp != null else Transform2D.IDENTITY
	var ps: Vector2 = xf * (player_node as Node2D).global_position
	return Rect2(ps + Vector2(-8.0, -40.0), Vector2(16.0, 40.0))


func _assert_hint_above_player(tag: String, hint: Control, owner_node: Node2D, room_node: Node) -> void:
	var player_node: Node = room_node.get("player") as Node
	var rect: Rect2 = WorldHintClamp.screen_rect(hint, owner_node)
	var body: Rect2 = _player_body_screen_rect(player_node, room_node)
	var vp: Viewport = room_node.get_viewport()
	var xf: Transform2D = vp.get_canvas_transform() if vp != null else Transform2D.IDENTITY
	var ps: Vector2 = xf * (player_node as Node2D).global_position
	var in_view: bool = rect.position.x >= 3.9 and rect.position.y >= 3.9 and rect.end.x <= 476.1 and rect.end.y <= 266.1 and rect.size.x > 4.0 and rect.size.y > 4.0
	_check(hint != null and hint.visible and in_view, "%s 交互提示完整 clamp 在 480×270 视口内（rect=%s）" % [tag, str(rect)])
	_check(not rect.intersects(body) and rect.end.y <= ps.y - 56.0 + 0.5,
		"%s 交互提示锚定主角头顶上方不与 56px 角色碰撞框/身体重叠（hint=%s body=%s head=%.1f）" % [tag, str(rect), str(body), ps.y - 56.0])
	_check(hint.z_index >= WorldHintClamp.HINT_Z_INDEX and not hint.z_as_relative and hint.z_index > (player_node as CanvasItem).z_index,
		"%s 交互提示 Z-Index 高于角色/场景（z=%d player=%d, absolute）" % [tag, hint.z_index, (player_node as CanvasItem).z_index])


func _landing_safe(room_id: String, land_x: float) -> bool:
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	if r.is_empty():
		return false
	var w: float = float(r.get("width", 0.0))
	if land_x < 24.0 or land_x > w - 24.0:
		return false
	if float(r.get("bridge_cliff_x", 0.0)) > 0.0:
		return false
	for g in (r.get("floor_gaps", []) as Array):
		var gap: Array = g as Array
		if gap.size() >= 2 and land_x >= float(gap[0]) - 16.0 and land_x <= float(gap[1]) + 16.0:
			return false
	var world: Dictionary = dl.call("get_room", room_id) as Dictionary
	for prop_v in (world.get("props", []) as Array):
		var prop: Dictionary = prop_v as Dictionary
		if str(prop.get("kind", "")) == "ruined_grand_gate" and absf(land_x - float(prop.get("x", -999.0))) < 18.0:
			return false
	return true


func _is_shortcut_gate_node(n: Node) -> bool:
	if n == null or not is_instance_valid(n):
		return false
	var nm: String = str(n.name)
	if nm.begins_with("ShortcutGate") or nm.begins_with("ShortcutGate_"):
		return true
	var scr: Variant = n.get_script()
	if scr is Script:
		return str((scr as Script).resource_path).ends_with("ShortcutGate.gd")
	return false


func _equip_weapon(item_id: String) -> String:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return ""
	var uid: String = str(created[0])
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")
	return uid


func _spawn_dummy(room_node: Node, player_node: Node, suffix: String, offset: Vector2) -> Node:
	var cfg: Dictionary = {
		"id": "v92_dummy_%s" % suffix,
		"name": "试招墨影",
		"tier": "common",
		"archetype": "melee",
		"max_hp": 99999,
		"max_poise": 99999.0,
		"attack_damage": 1,
		"xp_reward": 10,
		"x": (player_node as Node2D).global_position.x + offset.x,
		"y": (player_node as Node2D).global_position.y + offset.y,
	}
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room_node.add_child(mob)
	mob.global_position = (player_node as Node2D).global_position + offset
	mob.set_physics_process(false)
	mob.set("current_hp", 99999)
	mob.set("current_poise", 99999.0)
	await _frames(1)
	return mob


func _attack_until_hit(player_node: Node, dummy: Node, max_frames: int = 90) -> bool:
	var hp0: int = int(dummy.get("current_hp"))
	player_node.call("_finish_attack")
	player_node.set("_combo_step", 0)
	player_node.set("_combo_window_timer", 0.0)
	player_node.call("clear_all_inputs")
	player_node.set("facing", 1)
	player_node.call("set_facing", 1)
	player_node.set("controls_enabled", true)
	player_node.set("combat_enabled", true)
	await _physics(1)
	player_node.call("_queue_attack", "light", 0)
	for _i in range(max_frames):
		await physics_frame
		gs.call("cancel_hitstop")
		Engine.time_scale = 1.0
		if int(dummy.get("current_hp")) < hp0:
			await _frames(2)
			return true
	await _frames(2)
	return int(dummy.get("current_hp")) < hp0


func _slot_entries(slot: String) -> Array:
	var out: Array = []
	for e_v in (am.call("get_sfx_slot_logs_for", slot) as Array):
		var e: Dictionary = e_v as Dictionary
		if bool(e.get("loaded", false)):
			out.append(e)
	return out


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ask = root.get_node("ActiveSkillSystem")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	st = root.get_node("StoryToast")
	router = root.get_node("SceneRouter")
	_backup_user_files()
	_clean_user_saves()
	ics.load_bindings()
	ics.reset_defaults()
	_cancel_stop()

	await _test_1_hud_compact_five_zones()
	await _test_2_hud_hints_above_player_and_layer()
	await _test_3_weapon_sfx_data_and_runtime()
	await _test_4_steles_legacy_replacement_and_behavior()
	await _test_5_prologue_gate_and_same_chapter_rules()

	_cancel_stop()
	_restore_user_files()
	_remove_tmp(TMP_SAVE)
	_remove_tmp(TMP_OLD_SAVE)
	ics.call("reset_defaults")
	await _frames(2)
	print("TOTAL CHECKS: %d" % _checks)
	print("FAILURES: %d" % _failures.size())
	if _failures.is_empty():
		print("=== VERIFY_V9_2_HUD_SFX_STELES ALL CHECKS PASSED ===")
		quit(0)
	else:
		for f in _failures:
			printerr("  - " + f)
		print("=== VERIFY_V9_2_HUD_SFX_STELES FAILED ===")
		quit(1)


# ==================== 1. HUD 紧凑五区 ====================
func _test_1_hud_compact_five_zones() -> void:
	print("--- 1. HUD 紧凑五区（左上状态坞/右上贴边小地图+资源条/左下葫芦方槽/右下四技能方槽/ChestRewardPopup/全屏UI隐藏） ---")
	ics.call("simulate_device_input", KB)
	var room: Node = await _open_room("ch1_01")
	await _clear_enemies()
	var hud: Node = room.get("hud") as Node
	var player_node: Node = room.get("player") as Node
	_check(hud != null, "RoomSceneBase 挂载 GameHud")
	if hud == null:
		await _close_room(room)
		return

	# ---- 左上状态坞 ----
	var dock_rect: Rect2 = hud.call("get_status_dock_rect") as Rect2
	_check(dock_rect.position.is_equal_approx(Vector2(4.0, 4.0)) and dock_rect.size.x <= 140.0 and dock_rect.size.y <= 50.0 and VIEW_RECT.encloses(dock_rect),
		"左上状态坞紧凑锚定左上角 (4,4) %s，显著小于旧大条" % str(dock_rect.size))
	var status_dock: Control = hud.find_child("StatusDock", true, false) as Control
	_check(status_dock != null and status_dock.get_theme_stylebox("panel") is StyleBoxTexture
		and str(status_dock.get_meta("ink_ui_skin", "")) == UiThemeFactory.SKIN_ID and str(status_dock.get_meta("ink_ui_variant", "")) == "inset",
		"状态坞复用 ui-indie-kit 暗墨细铜框 inset 材质（ink_ui_skin=%s）" % str(status_dock.get_meta("ink_ui_skin", "")) if status_dock != null else "状态坞缺失")
	var level_badge: Control = hud.get("_level_badge") as Control
	var level_lbl: Label = hud.get("_level_label") as Label
	_check(level_badge != null and level_lbl != null and level_lbl.text == str(int(gs.get("level")))
		and level_badge.size.x <= 26.0 and level_badge.size.y <= 26.0 and level_badge.is_ancestor_of(level_lbl) and dock_rect.encloses(_ctrl_rect(level_badge)),
		"状态坞左侧嵌菱形等级徽章（数字 %s，%s）" % [level_lbl.text if level_lbl != null else "?", str(level_badge.size if level_badge != null else Vector2.ZERO)])
	var hp_fill: ColorRect = hud.get("_hp_fill") as ColorRect
	var ink_fill: ColorRect = hud.get("_ink_fill") as ColorRect
	var stam_fill: ColorRect = hud.get("_stamina_fill") as ColorRect
	var xp_fill: ColorRect = hud.get("_xp_fill") as ColorRect
	var hp_lbl: Label = hud.get("_hp_label") as Label
	_check(hp_fill != null and ink_fill != null and stam_fill != null and xp_fill != null and hp_lbl != null
		and status_dock.is_ancestor_of(hp_fill) and status_dock.is_ancestor_of(ink_fill) and status_dock.is_ancestor_of(stam_fill) and status_dock.is_ancestor_of(xp_fill),
		"状态坞右侧紧贴叠放气血/墨意/耐力/经验条与紧凑数值")
	_check(hp_fill.color.r > hp_fill.color.g and hp_fill.color.r > hp_fill.color.b
		and ink_fill.color.g > ink_fill.color.r and ink_fill.color.b > ink_fill.color.r
		and stam_fill.color.r > stam_fill.color.b and xp_fill.size.y <= 2.0 and hp_lbl.text.contains("/") and hp_lbl.text.contains(str(int(gs.get("max_hp")))),
		"暗红血/青玉墨/琥珀耐力/最底纤细经验线配色与紧凑数值正确（HP %s）" % hp_lbl.text)
	var room_lbl: Label = hud.get("_room_label") as Label
	var all_labels: Array = hud.find_children("*", "Label", true, false) as Array
	var region_label_count: int = 0
	for lv in all_labels:
		if str((lv as Label).text).contains("绝迹石阶"):
			region_label_count += 1
	_check(room_lbl != null and room_lbl.text == "绝迹石阶" and str(hud.call("get_room_subtitle_text")) == "绝迹石阶"
		and room_lbl.get_theme_font_size("font_size") <= 7 and status_dock.is_ancestor_of(room_lbl)
		and room_lbl.position.y >= status_dock.size.y * 0.6 and region_label_count == 1,
		"地区名收起为框底左下淡墨副字「%s」（无大号浮空字，唯一标签）" % (room_lbl.text if room_lbl != null else "?"))

	# ---- 右上贴边小地图 + 资源小条 ----
	var mm: Node = hud.call("get_minimap") as Node
	var mm_rect: Rect2 = mm.call("get_minimap_rect") as Rect2
	_check(mm != null and mm_rect.position.is_equal_approx(Vector2(372.0, 4.0)) and mm_rect.size.is_equal_approx(Vector2(104.0, 54.0))
		and mm_rect.end.x <= 476.0 and mm_rect.position.y <= 4.0 and VIEW_RECT.encloses(mm_rect),
		"小地图紧贴右上边缘 (372,4) 104×54，不再悬于右中部 y=96（%s）" % str(mm_rect))
	var mm_bg: Panel = mm.get("_bg") as Panel
	_check(mm_bg != null and mm_bg.get_theme_stylebox("panel") is StyleBoxTexture and str(mm_bg.get_meta("ink_ui_variant", "")) == "inset" and mm_bg.modulate.a < 1.0,
		"小地图半透明暗墨细铜框（alpha=%.2f）" % (mm_bg.modulate.a if mm_bg != null else 1.0))
	var res_rect: Rect2 = hud.call("get_resource_strip_rect") as Rect2
	_check(res_rect.position.y >= mm_rect.end.y + 1.0 and res_rect.position.y <= mm_rect.end.y + 4.0
		and absf(res_rect.position.x - mm_rect.position.x) <= 1.0 and res_rect.end.x <= 477.0 and VIEW_RECT.encloses(res_rect),
		"紧凑资源小条紧贴小地图正下方（res=%s / mm=%s）" % [str(res_rect), str(mm_rect)])
	var res_panel: Control = hud.find_child("ResourceStrip", true, false) as Control
	var lore_icon: TextureRect = hud.get("_lore_icon") as TextureRect
	var loot_icon: TextureRect = hud.get("_loot_icon") as TextureRect
	var mute_icon: Control = hud.get("_mute_icon") as Control
	var lore_lbl: Label = hud.get("_lore_label") as Label
	var loot_lbl: Label = hud.get("_loot_label") as Label
	var mute_lbl: Label = hud.get("_mute_label") as Label
	var diff_lbl: Label = hud.get("_difficulty_label") as Label
	_check(res_panel != null and str(res_panel.get_meta("ink_ui_skin", "")) == UiThemeFactory.SKIN_ID
		and lore_icon != null and lore_icon.texture != null and loot_icon != null and loot_icon.texture != null
		and mute_icon != null and res_panel.is_ancestor_of(lore_lbl) and res_panel.is_ancestor_of(loot_lbl) and res_panel.is_ancestor_of(mute_lbl),
		"资源小条含残卷/行囊/静音图标（真实纹理）+ 数字/状态/难度角标收编")
	_check(lore_lbl.text == "%d/%d" % [int(gs.call("get_collected_lore_count")), int(gs.call("get_lore_total"))]
		and not lore_lbl.text.contains("残卷")
		and loot_lbl.text == str(int(gs.call("get_total_item_count"))) and not loot_lbl.text.contains("行囊")
		and mute_lbl.text == "M" and diff_lbl != null and diff_lbl.text == str(gs.call("get_difficulty_def").get("badge", "寻常"))
		and lore_lbl.position.y < res_panel.size.y and loot_lbl.position.y < res_panel.size.y,
		"资源条仅显示紧凑图标+数字（残卷 %s / 行囊 %s / 静音 %s / 难度 %s），无散落白字" % [lore_lbl.text, loot_lbl.text, mute_lbl.text, diff_lbl.text if diff_lbl != null else "?"])

	# ---- 左下葫芦方槽 ----
	var gourd_rect: Rect2 = hud.call("get_gourd_slot_rect") as Rect2
	var gourd_badge: Control = hud.find_child("GourdBadge", true, false) as Control
	var gourd_icon: TextureRect = hud.get("_gourd_icon") as TextureRect
	var gourd_lbl: Label = hud.get("_gourd_label") as Label
	var gourd_keycap: Label = hud.get("_gourd_keycap_label") as Label
	_check(gourd_rect.size.x <= 32.0 and gourd_rect.size.y <= 32.0 and gourd_rect.size.x >= 26.0 and gourd_rect.position.x <= 6.0
		and gourd_rect.end.y >= 264.0 and VIEW_RECT.encloses(gourd_rect) and gourd_badge != null
		and str(gourd_badge.get_meta("ink_ui_skin", "")) == UiThemeFactory.SKIN_ID,
		"左下葫芦改为单个紧凑古铜方槽 %s" % str(gourd_rect.size))
	_check(gourd_icon != null and gourd_icon.texture != null and gourd_lbl != null and gourd_lbl.text == str(int(gs.get("gourd_charges")))
		and gourd_lbl.get_theme_font_size("font_size") >= 10 and gourd_keycap != null and gourd_keycap.text == "H"
		and gourd_badge.is_ancestor_of(gourd_icon) and gourd_badge.is_ancestor_of(gourd_lbl) and gourd_badge.is_ancestor_of(gourd_keycap)
		and gourd_keycap.position.x <= 4.0 and gourd_keycap.position.y <= 4.0 and gourd_lbl.position.x >= gourd_badge.size.x * 0.25 and gourd_lbl.position.y >= gourd_badge.size.y * 0.3,
		"葫芦方槽：葫芦图标 + 左上小键帽 H + 右下大号余量数字 %s（无宽文字框）" % (gourd_lbl.text if gourd_lbl != null else "?"))
	var visible_long_gourd_text: bool = false
	for lv2 in all_labels:
		var ltext: String = str((lv2 as Label).text)
		if ltext.contains("回满100%") or ltext.contains("葫芦 ") or ltext.contains("回满 %") or ltext.contains("100%"):
			visible_long_gourd_text = true
	_check(not visible_long_gourd_text, "HUD 常驻标签已无「回满100%」「葫芦 x/y」等宽文字")
	var g_tip: String = str(hud.call("get_gourd_tooltip_text"))
	_check(g_tip.contains("葫芦") and g_tip.contains("100%") and g_tip.contains("1") and str(gs.call("get_gourd_description")).contains("100%"),
		"葫芦余量/回血比例仍可通过 tooltip 与描述接口获得（%s）" % g_tip)
	# 余量数字实时刷新
	var old_charges: int = int(gs.get("gourd_charges"))
	gs.set("gourd_charges", 2)
	gs.gourd_changed.emit(2, int(gs.get("gourd_max_charges")))
	await _frames(2)
	_check(gourd_lbl.text == "2", "葫芦方槽大号余量数字随 gourd_changed 实时刷新（2）")
	gs.set("gourd_charges", old_charges)
	gs.gourd_changed.emit(old_charges, int(gs.get("gourd_max_charges")))
	await _frames(1)
	# 手柄/键盘键帽切换
	ics.call("simulate_device_input", GP)
	await _frames(2)
	_check(gourd_keycap.text == "D↓", "手柄模式葫芦方槽左上加键帽切为手柄键 D↓（实际 %s）" % gourd_keycap.text)
	ics.call("simulate_device_input", KB)
	await _frames(2)
	_check(gourd_keycap.text == "H", "切回键鼠葫芦方槽左上加键帽恢复 H")

	# ---- 右下四技能紧凑方槽 ----
	ask.call("unlock_all_four_ink_arts")
	await _frames(2)
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	await _frames(2)
	var skill_row: Control = hud.find_child("SkillSlotRow", true, false) as Control
	var row_rect: Rect2 = hud.call("get_skill_row_rect") as Rect2
	var skill_badges: Array = hud.get("_skill_badges") as Array
	var skill_labels: Array = hud.get("_skill_labels") as Array
	var skill_icons: Array = hud.get("_skill_icons") as Array
	_check(skill_badges.size() == 4 and skill_labels.size() == 4 and skill_icons.size() == 4 and skill_row != null
		and row_rect.size.x <= 130.0 and row_rect.size.y <= 30.0 and row_rect.end.x <= 476.0 and row_rect.end.y <= 266.0 and row_rect.position.y >= 230.0 and VIEW_RECT.encloses(row_rect),
		"右下四个墨技改为紧挨紧凑方槽行 %s（总宽 ≤130，释放底部空间）" % str(row_rect.size))
	var slots_layout_ok: bool = true
	var slots_text_ok: bool = true
	var keycaps: Array[String] = ["1/Y", "2/X", "3/B", "4/A"]
	var skill_names: Array[String] = ["墨波", "飞白", "镇岳", "引魂", "墨意不足", "空"]
	for i in range(4):
		var badge: Control = skill_badges[i] as Control
		var lbl: Label = skill_labels[i] as Label
		var icon: TextureRect = skill_icons[i] as TextureRect
		var br: Rect2 = _ctrl_rect(badge)
		if br.size.x > 30.0 or br.size.y > 30.0 or br.size.x < 24.0 or br.size.y < 24.0 or not VIEW_RECT.encloses(br):
			slots_layout_ok = false
		if i > 0:
			var prev: Rect2 = _ctrl_rect(skill_badges[i - 1] as Control)
			var gap: float = br.position.x - prev.end.x
			if gap < 0.0 or gap > 4.5:
				slots_layout_ok = false
		if icon.texture == null or not icon.visible:
			slots_layout_ok = false
		if lbl.text != keycaps[i] or lbl.get_theme_font_size("font_size") > 6:
			slots_text_ok = false
		var state: String = str(badge.get_meta("slot_state", ""))
		if state != "ready":
			slots_text_ok = false
		for sn in skill_names:
			if lbl.text.contains(sn):
				slots_text_ok = false
	_check(slots_layout_ok, "四技能方槽 28×28 紧邻（间距 2~4px）+ 真实技能图标，右侧/底部紧贴 4px 安全边")
	_check(slots_text_ok, "四技能槽仅图标 + 角落极简键帽 1/Y 2/X 3/B 4/A + 就绪发光边（无技能名长文本）")
	# 墨能不足 / 冷却状态
	gs.set("ink_intent", 0.0)
	await _frames(2)
	var no_ink_seen: bool = false
	for i2 in range(4):
		if str((skill_badges[i2] as Control).get_meta("slot_state", "")) == "no_ink":
			no_ink_seen = true
	_check(no_ink_seen, "墨能不足时技能方槽切换 no_ink 状态发光边")
	gs.set("ink_intent", 100.0)
	await _frames(2)
	ask.call("clear_all_cooldowns")
	player_node.set("_is_casting_skill", false)
	player_node.set("_skill_iframe_active", false)
	await _frames(1)
	var cast_ok: bool = bool(player_node.call("try_cast_active_skill", 0))
	await _frames(2)
	var cd_shown: bool = cast_ok and str((skill_labels[0] as Label).text).contains("s") and str((skill_badges[0] as Control).get_meta("slot_state", "")) == "cooldown"
	_check(cd_shown, "技能冷却中角落角标显示剩余秒数（%s）+ 冷却状态发光边（state=%s）" % [str((skill_labels[0] as Label).text), str((skill_badges[0] as Control).get_meta("slot_state", ""))])
	ask.call("clear_all_cooldowns")
	await _frames(2)
	_check(str((skill_labels[0] as Label).text) == "1/Y" and str((skill_badges[0] as Control).get_meta("slot_state", "")) == "ready",
		"冷却结束恢复极简键帽 1/Y + ready 发光边")
	_cancel_stop()

	# ---- ChestRewardPopup 安全位 ----
	var popup: Node = room.get("chest_reward_popup") as Node
	var payload: Dictionary = {
		"title": "素木匣 · 战利品", "chest_rarity": "common", "bonus_energy": 1, "bonus_branch_name": "玄墨",
		"items": [
			{"item_id": "wpn_ch1_nameless_sword", "name": "无名铁剑", "icon_path": "res://assets/sprites/ui/icons/gear/icon_iron_sword.png", "rarity": "common", "quantity": 1},
			{"item_id": "ink_crystal", "name": "残墨晶", "icon_path": "", "rarity": "spirit", "quantity": 2},
		],
	}
	popup.call("show_rewards", payload)
	await _frames(3)
	var pop_rect: Rect2 = popup.call("get_panel_rect") as Rect2
	var overlaps_pop: bool = pop_rect.intersects(dock_rect) or pop_rect.intersects(mm_rect) or pop_rect.intersects(res_rect) or pop_rect.intersects(gourd_rect) or pop_rect.intersects(row_rect) or pop_rect.intersects(CENTER_SAFE)
	_check(bool(popup.call("is_popup_visible")) and VIEW_RECT.encloses(pop_rect) and not overlaps_pop,
		"V9.2 ChestRewardPopup (%s) 移至安全位，不与状态坞/小地图/资源条/葫芦/技能槽/中央战斗区重叠" % str(pop_rect))
	popup.call("dismiss")
	await _frames(2)

	# ---- 全屏模态 UI 自动隐藏小地图 ----
	var inv_panel: Node = room.get("inventory_panel") as Node
	inv_panel.call("open_panel")
	await _frames(2)
	_check(not mm.visible and bool(mm.call("is_hidden_by_ui")), "打开行囊全屏 UI → 小地图自动隐藏")
	inv_panel.call("close_panel")
	await _frames(2)
	_check(mm.visible and not bool(mm.call("is_hidden_by_ui")), "关闭行囊后小地图恢复")
	hud.call("toggle_pause")
	await _frames(2)
	_check(bool(hud.call("is_pause_open")) and not mm.visible and bool(mm.call("is_hidden_by_ui")), "打开暂停设置 → 小地图自动隐藏")
	hud.call("toggle_pause")
	await _frames(2)
	_check(not bool(hud.call("is_pause_open")) and mm.visible, "关闭暂停后小地图恢复")
	_cancel_stop()
	await _close_room(room)


# ==================== 2. 交互提示层级与头顶定位 ====================
func _test_2_hud_hints_above_player_and_layer() -> void:
	print("--- 2. 交互提示：Z-Index 高于角色 + 锚定主角头顶上方安全区（石碑/NPC/告示/引魂灯/宝箱） ---")
	ics.call("simulate_device_input", KB)
	# 石碑提示（camp_temple point_a 未激活；V9.4 point_a=前侧早到达端 camp_temple）
	var room: Node = await _open_room("camp_temple")
	await _clear_enemies()
	var player_node: Node = room.get("player") as Node
	var wp: Node = room.call("get_paired_warp_point", "ch1_01_lamp_pair", "a") as Node
	_check(wp != null, "camp_temple 存在 ch1_01_lamp_pair point_a 石碑实体")
	if wp != null:
		(player_node as Node2D).global_position = (wp as Node2D).global_position + Vector2(-22.0, 0.0)
		(player_node as Node2D).set("velocity", Vector2.ZERO)
		player_node.set("controls_enabled", false)
		await _frames(3)
		wp.call("set_player_near", true)
		await _frames(2)
		var hint: PanelContainer = wp.call("get_hint_panel") as PanelContainer
		_check(str(wp.call("get_hint_text")) == "需先激活后方石碑", "石碑未激活提示文本=「需先激活后方石碑」（%s）" % str(wp.call("get_hint_text")))
		_assert_hint_above_player("传送石碑提示", hint, wp as Node2D, room)
	# 宝箱提示（ch1_01 高台素木匣）
	var chests: Array = room.get("chests") as Array
	if not chests.is_empty():
		var chest: Node = chests[0] as Node
		(player_node as Node2D).global_position = (chest as Node2D).global_position
		player_node.set("controls_enabled", false)
		chest.call("set_player_near", true)
		await _frames(2)
		var chint: Control = chest.get("_hint") as Control
		_assert_hint_above_player("宝箱交互提示", chint, chest as Node2D, room)
		chest.call("set_player_near", false)
	_cancel_stop()
	await _close_room(room)

	# 营地 NPC / 告示牌 / 引魂灯提示 + 左边缘 clamp
	var camp: Node = await _open_room("camp_temple")
	await _clear_enemies()
	var p2: Node = camp.get("player") as Node
	p2.set("controls_enabled", false)
	var npcs: Array = camp.get("npcs") as Array
	if not npcs.is_empty():
		var npc: Node = npcs[0] as Node
		(p2 as Node2D).global_position = (npc as Node2D).global_position + Vector2(-24.0, 0.0)
		npc.call("set_player_near", true)
		await _frames(3)
		var nhint: Control = npc.call("get_hint_panel") as Control
		_check(str((npc.get("_hint_label") as Label).text).contains("对话"), "NPC 提示由 WorldHintClamp 统一托管")
		_assert_hint_above_player("NPC 交互提示", nhint, npc as Node2D, camp)
		npc.call("set_player_near", false)
	var notices: Array = camp.get("notice_boards") as Array
	if not notices.is_empty():
		var nb: Node = notices[0] as Node
		(p2 as Node2D).global_position = (nb as Node2D).global_position + Vector2(-22.0, 0.0)
		nb.call("set_player_near", true)
		await _frames(3)
		var bhint: Control = nb.get("_hint") as Control
		_assert_hint_above_player("告示牌交互提示", bhint, nb as Node2D, camp)
		nb.call("set_player_near", false)
	var lamp: Node = camp.get("shrine_lamp") as Node
	if lamp != null:
		(p2 as Node2D).global_position = (lamp as Node2D).global_position + Vector2(-24.0, 0.0)
		lamp.call("set_player_near", true)
		await _frames(3)
		var lhint: Control = lamp.get("_hint_panel") as Control
		_assert_hint_above_player("引魂灯交互提示", lhint, lamp as Node2D, camp)
		lamp.call("set_player_near", false)
	# 左边缘安全 clamp（玩家被放到 x=14，提示仍完整视口内且不遮角色）
	if not npcs.is_empty():
		var npc2: Node = npcs[0] as Node
		(npc2 as Node2D).global_position = Vector2(10.0, 230.0)
		(p2 as Node2D).global_position = Vector2(14.0, 230.0)
		npc2.call("set_player_near", true)
		await _frames(3)
		_assert_hint_above_player("左边缘 NPC 提示", npc2.call("get_hint_panel") as Control, npc2 as Node2D, camp)
		npc2.call("set_player_near", false)
	_cancel_stop()
	await _close_room(camp)


# ==================== 3. 五类武器独立可配置音效 ====================
func _test_3_weapon_sfx_data_and_runtime() -> void:
	print("--- 3. 五类武器独立可配置音效（模板字段/10 槽配置/真实 CC0 回退/热替换 pending/运行时独立 swing+hit 槽/抖动冷却） ---")
	# ---- 数据层 ----
	var tdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var by_type: Dictionary = {}
	for t_v in (tdoc.get("templates", []) as Array):
		by_type[str((t_v as Dictionary).get("type_id", ""))] = t_v as Dictionary
	var tpl_tags_ok: bool = by_type.size() == 6
	for tid in WEAPON_SFX_EXPECT.keys():
		var exp: Dictionary = WEAPON_SFX_EXPECT[tid] as Dictionary
		var tpl: Dictionary = by_type.get(tid, {}) as Dictionary
		if str(tpl.get("sfx_swing_tag", "")) != str(exp["swing"]) or str(tpl.get("sfx_hit_tag", "")) != str(exp["hit"]):
			tpl_tags_ok = false
			_failures.append("模板 %s sfx_swing_tag/sfx_hit_tag 不符" % tid)
	_check(tpl_tags_ok, "weapon_templates.json 6 类模板各自绑定独立 sfx_swing_tag / sfx_hit_tag（sword/spear/greatsword/axe/hammer/ranged_dart）")
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json")) as Dictionary
	var slots: Dictionary = cfg.get("slots", {}) as Dictionary
	_check(str(cfg.get("schema", "")) == "sfx_config_v1" and (cfg.get("buses", []) as Array) == ["Master", "BGM", "SFX", "UI", "Ambience"]
		and (cfg.get("locked_slots", []) as Array).size() == 11 and (cfg.get("reserved_slots", []) as Array).size() == 7 and slots.size() == 30,
		"sfx_config.json 保留 5 总线 / 11 锁定槽 / 7 预留槽 + 新增 12 武器槽（共 30）")
	var cfg_slots_ok: bool = true
	var pending_paths: Array[String] = []
	var fallback_ok: bool = true
	var ranges: Dictionary = {}
	for tid2 in WEAPON_SFX_EXPECT.keys():
		var exp2: Dictionary = WEAPON_SFX_EXPECT[tid2] as Dictionary
		for kind in ["swing", "hit"]:
			var slot_name: String = str(exp2[kind])
			var sd: Dictionary = slots.get(slot_name, {}) as Dictionary
			if sd.is_empty():
				cfg_slots_ok = false
				_failures.append("缺武器槽 %s" % slot_name)
				continue
			for k in ["path", "paths", "pending_file", "fallback_path", "fallback_paths", "pitch_min", "pitch_max", "volume_db", "bus", "pitch_jitter", "volume_jitter_db", "min_interval_sec", "source", "status", "todo"]:
				if not sd.has(k):
					cfg_slots_ok = false
					_failures.append("%s 缺字段 %s" % [slot_name, k])
			var pmin: float = float(sd.get("pitch_min", -1.0))
			var pmax: float = float(sd.get("pitch_max", -1.0))
			var cd: float = float(sd.get("min_interval_sec", -1.0))
			if not (pmin > 0.0 and pmin < pmax) or cd < 0.04 or cd > 0.08 or str(sd.get("bus", "")) != "SFX" \
				or not is_equal_approx(float(sd.get("pitch_jitter", 0.0)), 0.06) or not is_equal_approx(float(sd.get("volume_jitter_db", 0.0)), 1.5):
				cfg_slots_ok = false
			var pf: String = str(sd.get("pending_file", ""))
			if not pf.begins_with("res://assets/audio/sfx_custom/") or not pf.ends_with(".ogg") or not (sd.get("paths", []) as Array).has(pf):
				cfg_slots_ok = false
			pending_paths.append(pf)
			var fbs: Array = sd.get("fallback_paths", []) as Array
			if fbs.is_empty() or str(sd.get("fallback_path", "")) != str(fbs[0]) or str(sd.get("path", "")) != str(fbs[0]):
				fallback_ok = false
			for fp_v in fbs:
				var fp: String = str(fp_v)
				if not FileAccess.file_exists(fp) or not ResourceLoader.exists(fp):
					fallback_ok = false
				var f: FileAccess = FileAccess.open(fp, FileAccess.READ)
				if f == null or f.get_length() <= 1000:
					fallback_ok = false
				if f != null:
					f.close()
				var sres: Resource = load(fp)
				if not (sres is AudioStreamOggVorbis) or (sres as AudioStreamOggVorbis).get_length() <= 0.05:
					fallback_ok = false
			var src: Dictionary = sd.get("source", {}) as Dictionary
			if not str(src.get("license", "")).contains("CC0") or str(src.get("url", "")).is_empty():
				cfg_slots_ok = false
			ranges[slot_name] = [pmin, pmax, fbs.duplicate()]
	_check(cfg_slots_ok, "12 武器槽 schema 完整：pitch_min<max / volume_db / 冷却 0.04~0.08s / ±6% / ±1.5dB / pending_file 热替换路径 / 状态 todo / CC0 来源")
	var uniq_pending: Dictionary = {}
	for pp in pending_paths:
		uniq_pending[pp] = true
	_check(uniq_pending.size() == 12 and fallback_ok, "12 个待替换文件路径互不相同且全部缺失时回退真实 48kHz CC0 OGG 录音（非合成、非占位）")
	var slots_diff_ok: bool = true
	var sw_s: Array = ranges.get("sfx.weapon.sword.swing", []) as Array
	var sp_s: Array = ranges.get("sfx.weapon.spear.swing", []) as Array
	var gs_s: Array = ranges.get("sfx.weapon.greatsword.swing", []) as Array
	var gs_h: Array = ranges.get("sfx.weapon.greatsword.hit", []) as Array
	var ax_s: Array = ranges.get("sfx.weapon.axe.swing", []) as Array
	var ax_h: Array = ranges.get("sfx.weapon.axe.hit", []) as Array
	var hm_s: Array = ranges.get("sfx.weapon.hammer.swing", []) as Array
	var hm_h: Array = ranges.get("sfx.weapon.hammer.hit", []) as Array
	var rd_s: Array = ranges.get("sfx.weapon.ranged_dart.cast", []) as Array
	if sw_s.is_empty() or sp_s.is_empty() or gs_s.is_empty() or gs_h.is_empty() or ax_s.is_empty() or ax_h.is_empty() or hm_s.is_empty() or hm_h.is_empty() or rd_s.is_empty():
		slots_diff_ok = false
	else:
		if not (float(sp_s[0]) > float(sw_s[0]) and float(sp_s[1]) >= float(sw_s[1])):
			slots_diff_ok = false
		# 确定性 config 区间轻重层级（零重叠）：锤 < 斧 < 大剑 < 长剑 < 长枪 < 暗器
		if not (float(ax_s[0]) >= 0.70 and float(ax_s[1]) <= 0.76 and float(gs_s[0]) >= 0.80 and float(gs_s[1]) <= 0.88 \
			and float(hm_s[0]) >= 0.60 and float(hm_s[1]) <= 0.66 and float(hm_h[0]) >= 0.62 and float(hm_h[1]) <= 0.68 \
			and float(hm_s[1]) < float(ax_s[0]) and float(hm_h[1]) < float(ax_h[0]) \
			and float(ax_s[1]) < float(gs_s[0]) and float(ax_h[1]) < float(gs_h[0]) \
			and float(gs_s[1]) < float(sw_s[0]) and float(sp_s[0]) > float(gs_s[1]) and float(rd_s[0]) > float(sw_s[1])):
			slots_diff_ok = false
		if not (float(rd_s[0]) >= 1.14 and float(rd_s[1]) >= 1.24):
			slots_diff_ok = false
	_check(slots_diff_ok, "音高 config 区间确定性轻重层级（零重叠）：重锤 swing %.2f~%.2f·hit %.2f~%.2f（hammer.max < axe.min）/ 长剑 %.2f~%.2f / 长枪 %.2f~%.2f / 大剑 swing %.2f~%.2f·hit %.2f~%.2f / 斧头 swing %.2f~%.2f·hit %.2f~%.2f（axe.max < greatsword.min）/ 暗器 %.2f~%.2f" % [
		float(hm_s[0]) if hm_s.size() > 0 else 0.0, float(hm_s[1]) if hm_s.size() > 1 else 0.0,
		float(hm_h[0]) if hm_h.size() > 0 else 0.0, float(hm_h[1]) if hm_h.size() > 1 else 0.0,
		float(sw_s[0]) if sw_s.size() > 0 else 0.0, float(sw_s[1]) if sw_s.size() > 1 else 0.0,
		float(sp_s[0]) if sp_s.size() > 0 else 0.0, float(sp_s[1]) if sp_s.size() > 1 else 0.0,
		float(gs_s[0]) if gs_s.size() > 0 else 0.0, float(gs_s[1]) if gs_s.size() > 1 else 0.0,
		float(gs_h[0]) if gs_h.size() > 0 else 0.0, float(gs_h[1]) if gs_h.size() > 1 else 0.0,
		float(ax_s[0]) if ax_s.size() > 0 else 0.0, float(ax_s[1]) if ax_s.size() > 1 else 0.0,
		float(ax_h[0]) if ax_h.size() > 0 else 0.0, float(ax_h[1]) if ax_h.size() > 1 else 0.0,
		float(rd_s[0]) if rd_s.size() > 0 else 0.0, float(rd_s[1]) if rd_s.size() > 1 else 0.0])
	am.call("reload_sfx_config")
	var am_slots: Array = am.call("get_sfx_slot_ids") as Array
	var all_slots_loaded: bool = am_slots.size() == 30
	for tid3 in WEAPON_SFX_EXPECT.keys():
		var exp3: Dictionary = WEAPON_SFX_EXPECT[tid3] as Dictionary
		for kk in ["swing", "hit"]:
			if not am_slots.has(str(exp3[kk])) or (am.call("get_sfx_slot_def", str(exp3[kk])) as Dictionary).is_empty():
				all_slots_loaded = false
	_check(all_slots_loaded, "AudioManager.reload_sfx_config 后可读取全部 12 个武器独立槽位")
	# 静态守卫：严禁硬编码映射 / 合成波
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var am_src: String = FileAccess.get_file_as_string("res://scripts/autoload/AudioManager.gd")
	_check(not p_src.contains("sfx.weapon.") and not p_src.contains("sfx_swing_tag\" : \"sword") and not p_src.contains("ranged_dart") \
		and not wp_src.contains("sfx.weapon.") and not p_src.contains("AudioStreamGenerator") and not wp_src.contains("AudioStreamGenerator") and not am_src.contains("AudioStreamGenerator") and not am_src.contains("sine_wave"),
		"Player/WeaponProjectile/AudioManager 零按种类硬编码音效映射、零合成波（统一读模板 sfx_swing_tag/sfx_hit_tag + AudioManager 槽）")
	# 动态注册模板保留自定义音效键 / 缺省模板可读
	var dyn_custom: Dictionary = (by_type["sword"] as Dictionary).duplicate(true)
	dyn_custom["type_id"] = "v92_dyn_custom"
	dyn_custom["display_name"] = "试铸音刃"
	dyn_custom["sfx_swing_tag"] = "sfx.weapon.axe.swing"
	dyn_custom["sfx_hit_tag"] = "sfx.weapon.axe.hit"
	var reg_ok: bool = bool(dl.call("register_weapon_template", dyn_custom))
	var dyn_read: Dictionary = dl.call("get_weapon_template", "v92_dyn_custom") as Dictionary
	var dyn_fallback: Dictionary = (by_type["sword"] as Dictionary).duplicate(true)
	dyn_fallback["type_id"] = "v92_dyn_default"
	dyn_fallback["display_name"] = "无音效键试刃"
	dyn_fallback.erase("sfx_swing_tag")
	dyn_fallback.erase("sfx_hit_tag")
	var reg2: bool = bool(dl.call("register_weapon_template", dyn_fallback))
	var dyn_read2: Dictionary = dl.call("get_weapon_template", "v92_dyn_default") as Dictionary
	_check(reg_ok and str(dyn_read.get("sfx_swing_tag", "")) == "sfx.weapon.axe.swing" and str(dyn_read.get("sfx_hit_tag", "")) == "sfx.weapon.axe.hit"
		and reg2 and not dyn_read2.has("sfx_swing_tag"),
		"register_weapon_template 新模板自定义 sfx_swing_tag/sfx_hit_tag 可读，缺省字段模板同样可注册（回退旧真实池）")
	dl.call("reload_weapon_templates")

	# ---- 运行时：5 类武器独立 swing/cast + hit 配置槽 ----
	var room: Node = await _open_room("camp_temple")
	await _clear_enemies()
	var player_node: Node = room.get("player") as Node
	player_node.set("controls_enabled", true)
	player_node.set("combat_enabled", true)
	(player_node as Node2D).global_position = Vector2(180.0, 230.0)
	(player_node as Node2D).set("velocity", Vector2.ZERO)
	player_node.call("clear_all_inputs")
	await _physics(3)
	var seen_swing_slots: Dictionary = {}
	var seen_hit_slots: Dictionary = {}
	var runtime_ok: bool = true
	var recorded_norm: Dictionary = {}
	for tid4 in ["sword", "spear", "greatsword", "axe", "hammer", "ranged_dart"]:
		var exp4: Dictionary = WEAPON_SFX_EXPECT[tid4] as Dictionary
		var is_ranged: bool = tid4 == "ranged_dart"
		gs.set("ink_intent", 100.0)
		ask.call("clear_all_cooldowns")
		am.call("reset_sfx_slot_cooldowns")
		am.call("clear_sfx_slot_log")
		am.call("clear_sfx_log")
		var uid: String = _equip_weapon(str(TYPE_ITEMS[tid4]))
		await _frames(2)
		_check(not uid.is_empty() and str(player_node.call("get_weapon_template_type_id")) == tid4,
			"装备 %s 模板并热切换成功（%s）" % [tid4, str(TYPE_ITEMS[tid4])])
		var tpl_now: Dictionary = player_node.call("get_weapon_template") as Dictionary
		var exp_swing: String = str(tpl_now.get("sfx_swing_tag", ""))
		var exp_hit: String = str(tpl_now.get("sfx_hit_tag", ""))
		if exp_swing != str(exp4["swing"]) or exp_hit != str(exp4["hit"]):
			runtime_ok = false
		var dummy: Node = await _spawn_dummy(room, player_node, tid4, Vector2(64.0, 0.0) if is_ranged else Vector2(30.0, 0.0))
		(player_node as Node2D).global_position = Vector2(180.0, 230.0)
		(player_node as Node2D).set("velocity", Vector2.ZERO)
		player_node.set("facing", 1)
		player_node.call("set_facing", 1)
		player_node.call("clear_all_inputs")
		await _physics(2)
		am.call("reset_sfx_slot_cooldowns")
		am.call("clear_sfx_slot_log")
		am.call("clear_sfx_log")
		var hit_done: bool = await _attack_until_hit(player_node, dummy, 110)
		var swing_entries: Array = _slot_entries(exp_swing)
		var hit_entries: Array = _slot_entries(exp_hit)
		var swing_ok: bool = hit_done and not swing_entries.is_empty()
		var hit_ok: bool = hit_done and not hit_entries.is_empty()
		if not swing_ok or not hit_ok:
			runtime_ok = false
			_failures.append("%s 未捕获到独立 swing/hit 槽日志（swing=%d hit=%d hit_done=%s）" % [tid4, swing_entries.size(), hit_entries.size(), str(hit_done)])
		if swing_ok:
			var se: Dictionary = swing_entries[0] as Dictionary
			var slot_def: Dictionary = am.call("get_sfx_slot_def", exp_swing) as Dictionary
			var pmult: float = float(se.get("pitch_mult", 0.0))
			var pbase: float = float(se.get("pitch_base", 0.0))
			var pnorm: float = pbase / maxf(0.001, pmult)
			var pact: float = float(se.get("pitch_scale", 0.0))
			var vd: float = float(se.get("volume_db", 0.0)) - float(se.get("volume_base_db", 0.0))
			var cd: float = float(se.get("min_interval_sec", 0.0))
			var exp_cd: float = float(slot_def.get("min_interval_sec", 0.0))
			var path_ok: bool = str(se.get("path", "")).ends_with(str(exp4["fallback_swing"])) and not str(se.get("path", "")).contains("v9_2_custom_missing")
			if absf(pmult - float(exp4["combo"])) > 0.001 or pnorm < float(slot_def.get("pitch_min", 0.0)) - 0.001 or pnorm > float(slot_def.get("pitch_max", 1.0)) + 0.001 \
				or absf(pact / maxf(0.001, pbase) - 1.0) > 0.0601 or absf(vd) > 1.5001 or cd < 0.04 or cd > 0.08 or absf(cd - exp_cd) > 0.001 or not path_ok:
				runtime_ok = false
				_failures.append("%s swing 槽参数越界（mult=%.2f norm=%.3f jitter=%.3f vd=%.2f cd=%.2f path=%s）" % [tid4, pmult, pnorm, pact / maxf(0.001, pbase) - 1.0, vd, cd, str(se.get("path", ""))])
			recorded_norm[tid4] = pnorm
			seen_swing_slots[exp_swing] = true
		if hit_ok:
			var he: Dictionary = hit_entries[0] as Dictionary
			var hdef: Dictionary = am.call("get_sfx_slot_def", exp_hit) as Dictionary
			var hmult: float = float(he.get("pitch_mult", 0.0))
			var hbase: float = float(he.get("pitch_base", 0.0))
			var hnorm: float = hbase / maxf(0.001, hmult)
			var hact: float = float(he.get("pitch_scale", 0.0))
			var hvd: float = float(he.get("volume_db", 0.0)) - float(he.get("volume_base_db", 0.0))
			var exp_combo: float = float(exp4["combo"]) if not is_ranged else 1.0
			var hpath_ok: bool = str(he.get("path", "")).ends_with(str(exp4["fallback_hit"]))
			if absf(hmult - exp_combo) > 0.001 or hnorm < float(hdef.get("pitch_min", 0.0)) - 0.001 or hnorm > float(hdef.get("pitch_max", 1.0)) + 0.001 \
				or absf(hact / maxf(0.001, hbase) - 1.0) > 0.0601 or absf(hvd) > 1.5001 or not hpath_ok:
				runtime_ok = false
				_failures.append("%s hit 槽参数越界（mult=%.2f norm=%.3f path=%s）" % [tid4, hmult, hnorm, str(he.get("path", ""))])
			seen_hit_slots[exp_hit] = true
		# 仅使用本模板两槽（无跨类串音）
		var used_weapon_slots: Dictionary = {}
		for le_v in (am.call("get_sfx_slot_log") as Array):
			var sname: String = str((le_v as Dictionary).get("slot", ""))
			if sname.begins_with("sfx.weapon."):
				used_weapon_slots[sname] = true
		if used_weapon_slots.has(exp_swing) == false or used_weapon_slots.has(exp_hit) == false:
			runtime_ok = false
		for usn in used_weapon_slots.keys():
			if str(usn) != exp_swing and str(usn) != exp_hit:
				runtime_ok = false
				_failures.append("%s 串用了其它武器槽 %s" % [tid4, str(usn)])
		dummy.queue_free()
		await _frames(1)
		player_node.call("_finish_attack")
		gs.call("cancel_hitstop")
		Engine.time_scale = 1.0
		await _frames(1)
	_check(runtime_ok, "6 类武器实测攻击分别读取各自独立 sfx_swing_tag/sfx_hit_tag：槽名/真实 CC0 回退路径/组合音高倍率 0.94/1.00/1.07/±6% 抖动/±1.5dB/冷却 0.04~0.08s 全部正确且零串槽")
	_check(seen_swing_slots.size() == 6 and seen_hit_slots.size() == 6 and not seen_swing_slots.has("sfx.weapon.sword.hit"),
		"6 类 swing/cast 槽与 6 类 hit 槽各 6 个互不相同（实捕获 swing=%d hit=%d）" % [seen_swing_slots.size(), seen_hit_slots.size()])
	# 确定性区间校验：绝不对单次随机抽样值做严格大小排序；仅验证实测采样值归一化后落在各自 config 区间内，
	# 轻重层级由上方 config 的 pitch_min/pitch_max（axe.max < greatsword.min）确定性断言
	var norm_bounds_ok: bool = recorded_norm.size() == 6
	var norm_slots_map: Dictionary = {
		"sword": "sfx.weapon.sword.swing",
		"spear": "sfx.weapon.spear.swing",
		"greatsword": "sfx.weapon.greatsword.swing",
		"axe": "sfx.weapon.axe.swing",
		"hammer": "sfx.weapon.hammer.swing",
		"ranged_dart": "sfx.weapon.ranged_dart.cast",
	}
	for tid5 in norm_slots_map.keys():
		var rr_v: Array = ranges.get(str(norm_slots_map[tid5]), []) as Array
		var nv: float = float(recorded_norm.get(tid5, -1.0))
		if rr_v.size() < 2 or nv < float(rr_v[0]) - 0.001 or nv > float(rr_v[1]) + 0.001:
			norm_bounds_ok = false
	_check(norm_bounds_ok, "实测采样音高（归一化）均落在各武器 config pitch_min~max 区间内：长剑 %.3f / 长枪 %.3f / 大剑 %.3f / 斧头 %.3f / 重锤 %.3f / 暗器 %.3f" % [
		float(recorded_norm.get("sword", 0.0)), float(recorded_norm.get("spear", 0.0)), float(recorded_norm.get("greatsword", 0.0)),
		float(recorded_norm.get("axe", 0.0)), float(recorded_norm.get("hammer", 0.0)), float(recorded_norm.get("ranged_dart", 0.0))])
	# 武器槽同音冷却实际生效
	am.call("reset_sfx_slot_cooldowns")
	am.call("clear_sfx_slot_log")
	var c1: bool = bool(am.call("play_sfx_slot", "sfx.weapon.sword.swing"))
	var c2: bool = bool(am.call("play_sfx_slot", "sfx.weapon.sword.swing"))
	var c2log: Dictionary = am.call("get_last_sfx_slot_log") as Dictionary
	_check(c1 and not c2 and bool(c2log.get("cooldown_skip", false)) and str(c2log.get("reason", "")) == "cooldown_skip",
		"武器槽位同样受 0.04~0.08s 同音冷却防刷屏约束（第二次被 cooldown_skip）")
	_cancel_stop()
	await _close_room(room)


# ==================== 4. 旧捷径铁门 → 配对传送石碑 ====================
func _test_4_steles_legacy_replacement_and_behavior() -> void:
	print("--- 4. 全图旧捷径→配对传送石碑：数据/场景无 ShortcutGate/双态美术/先开后通/双向落点/持久化/旧档迁移/小地图 ---")
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var raw_pairs: Array = doc.get("paired_warp_points", []) as Array
	var pair_ids: Array[String] = []
	for p_v in raw_pairs:
		pair_ids.append(str((p_v as Dictionary).get("pair_id", "")))
	_check(raw_pairs.size() == 4 and pair_ids.has("ch1_yidao_dukou_pair") and pair_ids.has("pro_03_duanbi_pair")
		and pair_ids.has("ch1_01_lamp_pair") and pair_ids.has("ch1_03_ferry_pair"),
		"paired_warp_points 保留 V9.1 驿道-古渡对 + 新增 3 条旧捷径替换对（共 %d 对）" % raw_pairs.size())
	var old_gate_keys: int = 0
	for r_v in (doc.get("rooms", []) as Array):
		var room_doc: Dictionary = r_v as Dictionary
		if room_doc.has("shortcut_gates") and not (room_doc.get("shortcut_gates", []) as Array).is_empty():
			old_gate_keys += 1
	_check(old_gate_keys == 0, "rooms.json 不再保留任何旧 shortcut_gates 铁门定义")
	var all_pairs_valid: bool = true
	var all_same_chapter: bool = true
	for p_v2 in raw_pairs:
		var pd: Dictionary = p_v2 as Dictionary
		if not bool(dl.call("validate_warp_pair", pd)):
			all_pairs_valid = false
		var ra: String = str((pd.get("point_a", {}) as Dictionary).get("room_id", ""))
		var rb: String = str((pd.get("point_b", {}) as Dictionary).get("room_id", ""))
		if str(dl.call("get_room_chapter_id", ra)) != str(dl.call("get_room_chapter_id", rb)):
			all_same_chapter = false
	_check(all_pairs_valid and all_same_chapter, "全部配对通过 validate_warp_pair 且两端同章（允许序章内 pro_02↔pro_03，零跨序章↔第一章）")
	var fake_cross1: Dictionary = {"pair_id": "fake_pro_to_ch1_v92", "chapter_id": "ch1", "label": "x", "point_a": {"room_id": "pro_03", "x": 1806, "y": 230, "label": "a", "landing_offset_x": 0}, "point_b": {"room_id": "camp_temple", "x": 338, "y": 230, "label": "b", "landing_offset_x": 0}}
	var fake_cross2: Dictionary = {"pair_id": "fake_ch1_to_pro_v92", "chapter_id": "ch1", "label": "x", "point_a": {"room_id": "ch1_01", "x": 1540, "y": 230, "label": "a", "landing_offset_x": 0}, "point_b": {"room_id": "pro_03", "x": 1806, "y": 230, "label": "b", "landing_offset_x": 0}}
	_check(not bool(dl.call("validate_warp_pair", fake_cross1)) and not bool(dl.call("validate_warp_pair", fake_cross2))
		and not bool(gs.call("is_warp_passage_allowed", "pro_03", "camp_temple")) and not bool(gs.call("is_warp_passage_allowed", "pro_02", "ch1_01")),
		"任何跨序章↔第一章配对仍被 validate_warp_pair / is_warp_passage_allowed 硬拒")

	for case_v in LEGACY_CASES:
		var c: Dictionary = case_v as Dictionary
		var legacy_id: String = str(c["legacy"])
		var pid: String = str(c["pair"])
		var a_room: String = str(c["a_room"])
		var b_room: String = str(c["b_room"])
		var ep_a_def: Dictionary = dl.call("get_warp_endpoint", pid, "a") as Dictionary
		var ep_b_def: Dictionary = dl.call("get_warp_endpoint", pid, "b") as Dictionary
		var a_x: float = float(ep_a_def.get("x", 0.0))
		var b_x: float = float(ep_b_def.get("x", 0.0))
		var land_a_x: float = a_x + float(ep_a_def.get("landing_offset_x", 0.0))
		var land_b_x: float = b_x + float(ep_b_def.get("landing_offset_x", 0.0))
		_check(is_equal_approx(a_x, float(c["a_x"])) and is_equal_approx(b_x, float(c["b_x"])) and _landing_safe(a_room, land_a_x) and _landing_safe(b_room, land_b_x),
			"%s 端点坐标保持原捷径位（%s %.0f / %s %.0f）且双向落点安全（%.0f / %.0f）" % [pid, a_room, a_x, b_room, b_x, land_a_x, land_b_x])
		# ---- 前侧 point_a 未激活：无旧门，暗石冷灰符文，仅提示拒传 ----
		var room_a: Node = await _open_room(a_room)
		await _clear_enemies()
		var old_nodes: int = 0
		for n in room_a.find_children("*", "", true, false):
			if _is_shortcut_gate_node(n):
				old_nodes += 1
		_check(old_nodes == 0 and (room_a.get("shortcut_gates") as Array).is_empty(),
			"%s 场景彻底无 ShortcutGate 旧铁门实体/碰撞/旧贴图（全节点扫描 0）" % a_room)
		var wp_a: Node = room_a.call("get_paired_warp_point", pid, "a") as Node
		_check(wp_a != null and absf((wp_a as Node2D).global_position.x - a_x) <= 1.0 and (wp_a as Node2D).global_position.y == 230.0,
			"%s 原捷径位置出现 PairedWarpPoint 实体 point_a（%.0f,230）" % [a_room, a_x])
		if wp_a == null:
			await _close_room(room_a)
			continue
		var spr_a: Sprite2D = wp_a.call("get_sprite") as Sprite2D
		_check(spr_a != null and spr_a.visible and spr_a.texture != null and spr_a.texture.resource_path.ends_with("warp_stele_locked.png")
			and str(wp_a.call("get_visual_state")) == "locked" and not (wp_a.call("get_point_light") as PointLight2D).visible
			and not bool((wp_a.call("get_ember_particles") as CPUParticles2D).emitting) and not (wp_a.call("get_floating_seal") as CanvasItem).visible,
			"%s point_a 未激活态：暗石冷灰符文（warp_stele_locked.png）+ 无点光/余烬/悬浮菱印" % a_room)
		var pa: Node = room_a.get("player") as Node
		(pa as Node2D).global_position = (wp_a as Node2D).global_position + Vector2(-22.0, 0.0)
		(pa as Node2D).set("velocity", Vector2.ZERO)
		pa.set("controls_enabled", false)
		await _frames(3)
		wp_a.call("set_player_near", true)
		await _frames(2)
		_check(str(wp_a.call("get_hint_text")) == "需先激活后方石碑" and bool((wp_a.call("get_hint_panel") as Control).visible),
			"%s 未激活 point_a 靠近提示「需先激活后方石碑」" % a_room)
		_assert_hint_above_player("%s point_a 提示" % a_room, wp_a.call("get_hint_panel") as Control, wp_a as Node2D, room_a)
		var before_room: String = str(gs.get("current_room_id"))
		room_a.call("handle_modal_input", _interact_key())
		await _frames(3)
		_check(str(gs.get("current_room_id")) == before_room and not bool(gs.call("is_warp_pair_unlocked", pid)) and (gs.get("unlocked_warp_pairs") as Dictionary).is_empty()
			and str(wp_a.call("get_last_interact_message")) == "需先激活后方石碑",
			"%s 未开 point_b 前按 E 拒传（房间不变，未写入 unlocked_warp_pairs）" % a_room)
		_cancel_stop()
		await _close_room(room_a)

		# ---- 后侧 point_b 激活：永久双写 + 双态美术 + 双向互传 + 小地图同步 ----
		var room_b: Node = await _open_room(b_room)
		await _clear_enemies()
		var wp_b: Node = room_b.call("get_paired_warp_point", pid, "b") as Node
		_check(wp_b != null and absf((wp_b as Node2D).global_position.x - b_x) <= 1.0, "%s 挂出配对石碑 point_b（%.0f,230）" % [b_room, b_x])
		if wp_b == null:
			await _close_room(room_b)
			continue
		var spr_b0: Sprite2D = wp_b.call("get_sprite") as Sprite2D
		_check(str(wp_b.call("get_visual_state")) == "locked" and spr_b0 != null and spr_b0.texture != null and spr_b0.texture.resource_path.ends_with("warp_stele_locked.png"),
			"%s point_b 激活前同为清晰可见暗石锁闭态" % b_room)
		var pb: Node = room_b.get("player") as Node
		(pb as Node2D).global_position = (wp_b as Node2D).global_position + Vector2(-22.0, 0.0)
		(pb as Node2D).set("velocity", Vector2.ZERO)
		pb.set("controls_enabled", false)
		await _frames(3)
		wp_b.call("set_player_near", true)
		await _frames(2)
		_check(str(wp_b.call("get_hint_text")).contains("激活石碑"), "%s 未开启 point_b 提示按 E 激活石碑（%s）" % [b_room, str(wp_b.call("get_hint_text"))])
		var opened_ok: bool = bool(wp_b.call("try_interact"))
		await _frames(2)
		_check(opened_ok and bool(gs.call("is_warp_pair_unlocked", pid)) and bool((gs.get("unlocked_warp_pairs") as Dictionary).get(pid, false))
			and bool((gs.get("consumed_world_ids") as Dictionary).get("warp:%s" % pid, false)),
			"%s 按 E 激活 point_b：永久写入 unlocked_warp_pairs + consumed_world_ids(warp:%s)" % [b_room, pid])
		var spr_b1: Sprite2D = wp_b.call("get_sprite") as Sprite2D
		var seal_b: Node2D = wp_b.call("get_floating_seal") as Node2D
		_check(spr_b1 != null and spr_b1.texture != null and spr_b1.texture.resource_path.ends_with("warp_stele_lit.png")
			and (wp_b.call("get_point_light") as PointLight2D).visible and bool((wp_b.call("get_ember_particles") as CPUParticles2D).emitting)
			and seal_b != null and seal_b.visible and seal_b.get_parent() == wp_b,
			"%s point_b 激活态：暖琥珀发光符文（warp_stele_lit.png）+ 呼吸 PointLight2D + 上升余烬 + 顶部悬浮菱形印" % b_room)
		_check(str(wp_b.call("get_hint_text")).contains("传送"), "%s point_b 激活后提示升级为可传送（%s）" % [b_room, str(wp_b.call("get_hint_text"))])
		# 小地图同步（ch1 或序章章节）
		var hud_b: Node = room_b.get("hud") as Node
		var mm_b: Node = hud_b.call("get_minimap") as Node
		await _frames(2)
		_check(str(mm_b.call("get_warp_state", pid, "a")) == "lit" and str(mm_b.call("get_warp_state", pid, "b")) == "lit",
			"%s 小地图两端石碑图标同步转为暖琥珀亮标（%s a/b=lit）" % [b_room, pid])
		var link_has: bool = false
		for lk_v in (mm_b.call("get_pair_links") as Array):
			if str((lk_v as Dictionary).get("pair_id", "")) == pid:
				link_has = true
		_check(link_has, "%s 小地图绘制 %s 配对连通虚线" % [b_room, pid])
		# 双向请求（B→A 与 A→B）落点安全
		var req_ba: bool = bool(gs.call("request_warp_pair", pid, "b"))
		var pend_ba: Variant = gs.get("pending_warp_landing")
		_check(req_ba and str(gs.get("current_room_id")) == a_room and typeof(pend_ba) == TYPE_VECTOR2
			and absf((pend_ba as Vector2).x - land_a_x) <= 1.0 and _landing_safe(a_room, land_a_x),
			"%s→%s B→A 双向互传请求成功，落点=point_a+offset 安全（%.0f）" % [b_room, a_room, land_a_x])
		var req_ab: bool = bool(gs.call("request_warp_pair", pid, "a"))
		var pend_ab: Variant = gs.get("pending_warp_landing")
		_check(req_ab and str(gs.get("current_room_id")) == b_room and typeof(pend_ab) == TYPE_VECTOR2
			and absf((pend_ab as Vector2).x - land_b_x) <= 1.0 and _landing_safe(b_room, land_b_x),
			"%s→%s A→B 双向互传请求成功，落点=point_b+offset 安全（%.0f）" % [a_room, b_room, land_b_x])
		gs.set("has_pending_warp_landing", false)
		# 存档持久化
		var saved: bool = bool(gs.call("save_game", TMP_SAVE, true))
		await _close_room(room_b)
		gs.call("start_new_journey")
		_check(not bool(gs.call("is_warp_pair_unlocked", pid)), "%s 新旅程清空配对石碑解锁记录" % pid)
		_check(saved and bool(gs.call("load_game", TMP_SAVE)) and bool(gs.call("is_warp_pair_unlocked", pid))
			and bool((gs.get("consumed_world_ids") as Dictionary).get("warp:%s" % pid, false)),
			"%s 存读档还原 unlocked_warp_pairs + consumed_world_ids 双写" % pid)
		var room_a2: Node = await _open_room(a_room, false)
		await _clear_enemies()
		var wp_a2: Node = room_a2.call("get_paired_warp_point", pid, "a") as Node
		_check(wp_a2 != null and str(wp_a2.call("get_visual_state")) == "lit" and (wp_a2.call("get_floating_seal") as CanvasItem).visible,
			"%s 读档后 point_a 石碑同步点亮 + 顶部悬浮菱形印可见" % a_room)
		# 旧档仅 unlocked_shortcuts[旧铁门 id] → 迁移到新 pair
		await _close_room(room_a2)
		gs.call("start_new_journey")
		gs.call("set_current_room", a_room)
		(gs.get("unlocked_shortcuts") as Dictionary)[legacy_id] = true
		(gs.get("consumed_world_ids") as Dictionary).clear()
		var old_saved: bool = bool(gs.call("save_game", TMP_OLD_SAVE, true))
		gs.call("start_new_journey")
		_check(old_saved and bool(gs.call("load_game", TMP_OLD_SAVE)), "%s 构造并回读仅 unlocked_shortcuts[%s] 旧档" % [a_room, legacy_id])
		_check(bool(gs.call("is_warp_pair_unlocked", pid)) and bool((gs.get("unlocked_warp_pairs") as Dictionary).get(pid, false))
			and bool((gs.get("consumed_world_ids") as Dictionary).get("warp:%s" % pid, false)),
			"%s 旧档捷径 %s 自动迁移为 unlocked_warp_pairs[%s] + warp 双写" % [a_room, legacy_id, pid])
		_check(bool((gs.get("unlocked_shortcuts") as Dictionary).get(legacy_id, false)) and bool((gs.get("consumed_world_ids") as Dictionary).get("shortcut:%s" % legacy_id, false)),
			"%s 旧 unlocked_shortcuts/consumed_world_ids 原字段双写保留兼容" % a_room)
		_remove_tmp(TMP_SAVE)
		_remove_tmp(TMP_OLD_SAVE)

	# ---- 真实 E + SceneRouter 双向淡入淡出 + 落点短无敌（ch1_01_lamp_pair：A=camp_temple 前侧 / B=ch1_01 后侧） ----
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var pid_lamp: String = "ch1_01_lamp_pair"
	gs.call("unlock_warp_pair", pid_lamp, false)
	var room_e1: Node = await _open_room("camp_temple", false)
	await _clear_enemies()
	var pe1: Node = room_e1.get("player") as Node
	var wpa: Node = room_e1.call("get_paired_warp_point", pid_lamp, "a") as Node
	(pe1 as Node2D).global_position = (wpa as Node2D).global_position + Vector2(-22.0, 0.0)
	(pe1 as Node2D).set("velocity", Vector2.ZERO)
	pe1.set("controls_enabled", false)
	await _frames(3)
	wpa.call("set_player_near", true)
	await _frames(2)
	room_e1.call("handle_modal_input", _interact_key())
	room_e1.queue_free()
	await _wait_transition_done()
	var room_e2: Node = current_scene
	_check(room_e2 != null and is_instance_valid(room_e2) and str(gs.get("current_room_id")) == "ch1_01",
		"A→B 真实按 E + SceneRouter 淡入淡出自 camp_temple 切至 ch1_01（%s）" % str(gs.get("current_room_id")))
	if room_e2 != null:
		await _frames(2)
		var pe2: Node = room_e2.get("player") as Node
		var pos2: Vector2 = (pe2 as Node2D).global_position
		_check(absf(pos2.x - 1506.0) <= 2.0 and absf(pos2.y - 230.0) <= 6.0 and _landing_safe("ch1_01", 1506.0),
			"落地精准安全（ch1_01 x=%.1f，预期 1506=1540-34）" % pos2.x)
		_check(bool(pe2.call("is_invulnerable")) and float(pe2.call("get_invulnerability_remaining")) > 0.18 and float(pe2.call("get_invulnerability_remaining")) <= 0.50,
			"落地淡入后带 ~0.45s 短无敌（剩余 %.2fs）" % float(pe2.call("get_invulnerability_remaining")))
		var hp0: int = int(gs.get("current_hp"))
		var hit_ok2: bool = bool(pe2.call("take_hit", 20, pos2.x - 30.0, null, false))
		_check(not hit_ok2 and int(gs.get("current_hp")) == hp0, "落点短无敌期间真实免疫受击（take_hit 被拒）")
		# B→A 真实返回
		await _clear_enemies()
		var wpb2: Node = room_e2.call("get_paired_warp_point", pid_lamp, "b") as Node
		(pe2 as Node2D).global_position = (wpb2 as Node2D).global_position + Vector2(-22.0, 0.0)
		(pe2 as Node2D).set("velocity", Vector2.ZERO)
		pe2.set("controls_enabled", false)
		await _frames(3)
		wpb2.call("set_player_near", true)
		await _frames(2)
		room_e2.call("handle_modal_input", _interact_key())
		await _wait_transition_done()
		var room_e3: Node = current_scene
		_check(room_e3 != null and is_instance_valid(room_e3) and str(gs.get("current_room_id")) == "camp_temple",
			"B→A 真实按 E + SceneRouter 淡入淡出切回 camp_temple（%s）" % str(gs.get("current_room_id")))
		if room_e3 != null:
			await _frames(2)
			var pe3: Node = room_e3.get("player") as Node
			var pos3: Vector2 = (pe3 as Node2D).global_position
			_check(absf(pos3.x - 306.0) <= 2.0 and absf(pos3.y - 230.0) <= 6.0 and _landing_safe("camp_temple", 306.0)
				and bool(pe3.call("is_invulnerable")),
				"B→A 落地精准安全（camp_temple x=%.1f，预期 306=338-32）+ 短无敌" % pos3.x)
			var mm3: Node = (room_e3.get("hud") as Node).call("get_minimap") as Node
			await _frames(2)
			_check(str(mm3.call("get_warp_state", pid_lamp, "a")) == "lit" and str(mm3.call("get_warp_state", pid_lamp, "b")) == "lit",
				"往返后小地图两端石碑图标保持亮标同步")
			await _close_room(room_e3)
	_cancel_stop()


# ==================== 5. 序章门禁红线与同章规则 ====================
func _test_5_prologue_gate_and_same_chapter_rules() -> void:
	print("--- 5. 序章门禁红线：同章内部石碑允许 / 跨第一章硬拒 / 未杀焚门守卫前任何石碑/门/灯均不可提前进第一章 ---")
	# 序章内部 pro_02↔pro_03 配对允许（先到 pro_02 point_b 激活），且绝不跨去 camp_temple/ch1_*
	gs.call("start_new_journey", "pro_01")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	_check(str(gs.get("current_room_id")) == "pro_01" and str(gs.get("current_chapter_id")) == "ch0_prologue" and not bool(gs.get("prologue_cleared")),
		"新档从序章 pro_01 开始且 prologue_cleared=false")
	var pro_room_p1: Node = await _open_room("pro_01", false)
	await _clear_enemies()
	_check((pro_room_p1.get("paired_warp_points") as Array).is_empty() and (pro_room_p1.find_children("ShortcutGate*", "", true, false) as Array).is_empty(),
		"pro_01 无石碑/旧铁门（序章入口无捷径）")
	await _close_room(pro_room_p1)

	gs.call("set_current_room", "pro_02")
	var room_p2: Node = await _open_room("pro_02", false)
	await _clear_enemies()
	var wp_pa: Node = room_p2.call("get_paired_warp_point", "pro_03_duanbi_pair", "a") as Node
	_check(wp_pa != null and str(wp_pa.call("get_visual_state")) == "locked", "pro_02 挂出序章内部配对 pro_03_duanbi_pair 前侧 point_a（初始锁闭）")
	var pp2: Node = room_p2.get("player") as Node
	if wp_pa != null:
		(pp2 as Node2D).global_position = (wp_pa as Node2D).global_position + Vector2(-22.0, 0.0)
		pp2.set("controls_enabled", false)
		wp_pa.call("set_player_near", true)
		await _frames(2)
		_check(not bool(wp_pa.call("try_interact")) and str(wp_pa.call("get_last_interact_message")) == "需先激活后方石碑",
			"pro_02 前侧 point_a 未激活后侧 point_b 前拒传（需先激活后方石碑）")
	await _close_room(room_p2)
	gs.call("set_current_room", "pro_03")
	var room_p3: Node = await _open_room("pro_03", false)
	await _clear_enemies()
	var wp_pb: Node = room_p3.call("get_paired_warp_point", "pro_03_duanbi_pair", "b") as Node
	_check(wp_pb != null and str(wp_pb.call("get_visual_state")) == "locked", "pro_03 挂出序章内部配对 pro_03_duanbi_pair 后侧 point_b（初始锁闭）")
	var pp3: Node = room_p3.get("player") as Node
	if wp_pb != null:
		(pp3 as Node2D).global_position = (wp_pb as Node2D).global_position + Vector2(-22.0, 0.0)
		(pp3 as Node2D).set("velocity", Vector2.ZERO)
		pp3.set("controls_enabled", false)
		await _frames(3)
		wp_pb.call("set_player_near", true)
		await _frames(2)
		var unlocked_p: bool = bool(wp_pb.call("try_interact"))
		await _frames(2)
		_check(unlocked_p and bool(gs.call("is_warp_pair_unlocked", "pro_03_duanbi_pair")) and not bool(gs.get("prologue_cleared")),
			"序章未通关时可在 pro_03 激活序章内部石碑 point_b（不改变 prologue_cleared）")
		var mm_p3: Node = (room_p3.get("hud") as Node).call("get_minimap") as Node
		await _frames(2)
		_check(str(mm_p3.call("get_warp_state", "pro_03_duanbi_pair", "a")) == "lit" and str(mm_p3.call("get_warp_state", "pro_03_duanbi_pair", "b")) == "lit",
			"序章小地图同步显示内部石碑对两端亮标")
		# B(pro_03) → A(pro_02)：落点 1414；再 A(pro_02) → B(pro_03)：落点 1836
		var req_p_ba: bool = bool(gs.call("request_warp_pair", "pro_03_duanbi_pair", "b"))
		var pend_p_ba: Variant = gs.get("pending_warp_landing")
		_check(req_p_ba and str(gs.get("current_room_id")) == "pro_02" and typeof(pend_p_ba) == TYPE_VECTOR2
			and absf((pend_p_ba as Vector2).x - 1414.0) <= 1.0 and _landing_safe("pro_02", 1414.0),
			"pro_03→pro_02 序章内部石碑反向互传成功，落点安全（1414）")
		var req_p_ab: bool = bool(gs.call("request_warp_pair", "pro_03_duanbi_pair", "a"))
		var pend_p_ab: Variant = gs.get("pending_warp_landing")
		_check(req_p_ab and str(gs.get("current_room_id")) == "pro_03" and typeof(pend_p_ab) == TYPE_VECTOR2
			and absf((pend_p_ab as Vector2).x - 1836.0) <= 1.0 and _landing_safe("pro_03", 1836.0),
			"pro_02→pro_03 序章内部石碑正向互传成功，落点安全（1836，避开断崖/裂隙/出口）")
		gs.set("has_pending_warp_landing", false)
		_check(str(gs.get("current_chapter_id")) == "ch0_prologue" and not bool(gs.get("prologue_cleared"))
			and not bool(gs.call("is_teleport_unlocked", "camp_temple")) and not bool(gs.call("is_teleport_unlocked", "ch1_01")),
			"序章内部传送不跨章、不污染第一章引魂灯、不置 prologue_cleared")
	await _close_room(room_p3)

	# 全图所有 pair / 传送入口在 pro_04 未杀焚门守卫前绝不可提前进第一章
	gs.call("set_current_room", "pro_04")
	var room_p4: Node = await _open_room("pro_04", false)
	await _frames(2)
	var boss_gk: Node = room_p4.call("get_active_boss") as Node if room_p4.has_method("get_active_boss") else room_p4.get("active_boss") as Node
	if boss_gk == null:
		boss_gk = room_p4.find_child("BossGatekeeper", true, false) as Node
	_check((room_p4.get("paired_warp_points") as Array).is_empty() and (room_p4.find_children("ShortcutGate*", "", true, false) as Array).is_empty(),
		"pro_04 无任何配对传送石碑/旧铁门实体（零提前通行/回退通道）")
	_check(str((dl.call("get_room", "pro_04") as Dictionary).get("right_room", "")) == "" and room_p4.get("chapter_gate") == null,
		"pro_04 无右出口 / 无第一章通道（击杀焚门守卫前绝不可直接离开）")
	_check(boss_gk != null and str(boss_gk.get("boss_id")) == "pro_boss_gatekeeper" and not bool(gs.get("prologue_cleared")),
		"pro_04 生成序章 Boss「焚门守卫」且未击杀（prologue_cleared=false）")
	var blocked_all_pairs: bool = true
	for p_v3 in (dl.call("get_warp_pairs") as Array):
		var pd3: Dictionary = p_v3 as Dictionary
		var pid3: String = str(pd3.get("pair_id", ""))
		if bool(gs.call("request_warp_pair", pid3, "a")) or bool(gs.call("request_warp_pair", pid3, "b")):
			blocked_all_pairs = false
		if str(gs.get("current_room_id")) != "pro_04":
			blocked_all_pairs = false
	_check(blocked_all_pairs, "未杀焚门守卫前：从 pro_04 请求任何配对石碑（含已激活序章内部对 / 第一章对）全部拒传，房间不变")
	_check(not bool(gs.call("is_warp_passage_allowed", "pro_04", "camp_temple")) and not bool(gs.call("is_warp_passage_allowed", "pro_04", "ch1_01"))
		and not bool(gs.call("is_warp_passage_allowed", "pro_03", "camp_temple")) and not bool(gs.call("is_warp_passage_allowed", "pro_02", "ch1_02")),
		"is_warp_passage_allowed 对序章→第一章任意跨章隧道硬拒")
	var fake_pair_ok: bool = bool(gs.call("unlock_warp_pair", "fake_pro_to_ch1_v92")) or bool(gs.call("unlock_warp_pair", "fake_ch1_to_pro_v92"))
	_check(not fake_pair_ok and not bool(gs.call("is_warp_passage_allowed", "pro_04", "ch1_04")),
		"伪造跨序章↔第一章 pair_id 无法解锁/通过")
	var tele_ok: bool = bool(gs.call("request_teleport", "camp_temple")) or bool(gs.call("request_teleport", "ch1_01")) or bool(gs.call("request_teleport", "ch1_02"))
	_check(not tele_ok and str(gs.get("current_room_id")) == "pro_04" and str(gs.get("current_chapter_id")) == "ch0_prologue",
		"未杀焚门守卫前借引魂灯进第一章同样被拒（房间/章节不变）")
	var boss_locked_ok: bool = bool(room_p4.call("_is_left_gate_locked"))
	_check(boss_locked_ok or not bool(gs.get("prologue_cleared")), "pro_04 后段雾门/退路保持锁闭，不因石碑系统被绕过")
	_cancel_stop()
	await _close_room(room_p4)
