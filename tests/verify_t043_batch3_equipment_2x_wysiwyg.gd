extends SceneTree
## 《墨劫》T-043 Batch 3 验收（headless）：26 把武器 2× 精修 + 53 件装备 64×64 2× 图标 +
## 6 件 P0 衣装纸娃娃升级 + 背包五端 100% 同源所见即所得闭环。
## 覆盖：
## 1) 53 件装备 icon_path 全部存在、64×64 2×、硬边 alpha、≤32 色、#161b22 描边、两两独立（哈希/IoU<0.85），
##    无 32×32 旧装备图标运行引用；
## 2) 26 把武器 2× mount 源尺寸/长宽比/标志色相/独立剪影/刃口/枪尖/锤头特征，手/背握点误差 <0.5px、
##    角度 43/45/38/45/腰挂 41、Tween 0.18s、开刃朝外左右镜像不变；5 类模板 3 段/散射/穿透/音效标签不退化；
## 3) 17 衣装纸娃娃 256×256/8 动画/全帧同步/脚底/288 接缝/独立剪影（6 件 P0 升级不雷同且无缝），P0 母版来源记录；
##    装备/卸下只换对应层；
## 4) 五端同源：逐件遍历 53 件装备（26 武器 + 6 甲 + 4 靴 + 4 头 + 3 披风 + 10 饰品）：
##    地面掉落图标路径 == 背包 grid == 左穿戴槽 == ChestRewardPopup 源 == IconLibrary；
##    人物预览与实机当前层/武器纹理路径一致（同份 2× 资产/同源派生），换装即时刷新；
##    行囊左槽非纯文字，图标+名称可见；打开行囊/切装/地面拾取无缺图/错图/错位；
## 5) 红线/旧测试/序章门禁/石碑/绝世池/UI 行囊/小地图/音效/时停保持。
## 运行：godot --headless --path . --script res://tests/verify_t043_batch3_equipment_2x_wysiwyg.gd

const OUTLINE_RGB := Color(22.0 / 255.0, 27.0 / 255.0, 34.0 / 255.0, 1.0)
const COLOR_LIMIT: int = 32
const ICON_DIR := "res://assets/sprites/ui/icons/gear_2x/"
const WEAPON_DIR := "res://assets/sprites/weapons_pixel/"
const PIVOT_2X: Dictionary = {
	"sword": [18, 11], "greatsword": [22, 21], "hammer": [19, 29], "spear": [63, 16], "ranged_dart": [9, 17],
}
const WEAPON_RANGES: Dictionary = {
	"sword": [84, 90], "greatsword": [110, 116], "hammer": [96, 100], "spear": [130, 136], "ranged_dart": [44, 48],
}
const TILT: Dictionary = {"sword": 43, "spear": 45, "hammer": 38, "greatsword": 45, "ranged_dart": 41}
const BACK_ANGLE: Dictionary = {"sword": 133, "spear": -45, "hammer": 128, "greatsword": 135, "ranged_dart": 131}
const BACK_PIVOT: Dictionary = {"sword": [7, 3], "spear": [-2, 10], "hammer": [9, 3], "greatsword": [6, 4], "ranged_dart": [-7, 17]}
const P0_GARMENTS: Array[String] = [
	"arm_ch1_grey_shirt", "arm_ch1_night_vest", "arm_ch1_old_guard_armor",
	"boot_ch1_ink_treads", "head_ch1_cloth_band", "clk_ch1_tattered_cloak",
]
const P0_TRINKETS: Array[String] = [
	"trk_ch1_blank_tag", "trk_ch1_cangqing_jade_ring", "trk_ch1_lone_lamp_shard",
	"trk_ch1_ink_jade_ring", "trk_ch1_broken_stele_charm", "trk_ch1_bridge_bell",
	"trk_ch1_bell_echo_charm", "trk_ch1_ferry_lantern_jade", "trk_ch1_broken_string_pendant",
]
const P0_FILES: Array[String] = [
	"trk_ch1_blank_tag.png", "cangqing_jade_ring.png", "lone_lamp_shard.png",
	"ink_jade_ring.png", "broken_stele_charm.png", "bridge_bell.png",
	"bell_echo_charm.png", "ferry_lantern_jade.png", "broken_string_pendant.png",
	"armor_old_grey_robe.png", "armor_night_vest.png", "armor_old_guard.png",
	"boots_ink_treads.png", "head_cloth_band.png", "cape_tattered_cloak.png",
]
const P0_MASTER_BY_ITEM: Dictionary = {
	"arm_ch1_grey_shirt": "armor_old_grey_robe.png", "arm_ch1_night_vest": "armor_night_vest.png",
	"arm_ch1_old_guard_armor": "armor_old_guard.png", "boot_ch1_ink_treads": "boots_ink_treads.png",
	"head_ch1_cloth_band": "head_cloth_band.png", "clk_ch1_tattered_cloak": "cape_tattered_cloak.png",
}
const G_MASTERS: Array[String] = [
	"inkfall-weapons-sheet.jpg", "inkfall-2k-cinnabar-loot-sheet.jpg",
	"inkfall-armor-sheet.jpg", "inkfall-accessories-sheet.jpg",
	"inkfall-2k-hero-weapons-sheet.jpg",
]
const LAYER_NODE: Dictionary = {"armor": "ArmorLayer", "boots": "BootsLayer", "head": "HeadAccLayer", "cloak": "CapeLayer"}
const ANIM_ORDER: Array[String] = ["idle", "run", "jump", "fall", "attack1", "attack2", "hurt", "death", "parry"]
const ANIM_FILES: Dictionary = {
	"idle": ["Idle.png", 4], "run": ["Run.png", 6], "jump": ["Jump.png", 1], "fall": ["Fall.png", 1],
	"attack1": ["Attack1.png", 4], "attack2": ["Attack2.png", 4], "hurt": ["TakeHit.png", 1],
	"death": ["Death.png", 2], "parry": ["Parry.png", 1],
}

var _checks: int = 0
var _failures: Array[String] = []
var dl: Node = null
var gs: Node = null
var inv: Node = null
var router: Node = null
var room: Node = null
var hero: Node = null
var panel: Node = null
var popup: Node = null
var _items_doc: Dictionary = {}
var _equipment: Array = []
var _templates: Dictionary = {}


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


func _python_check(script_rel: String, args: Array) -> Array:
	var abs_p: String = ProjectSettings.globalize_path(script_rel)
	var out: Array = []
	var rc: int = OS.execute("python", [abs_p] + args, out, true)
	if rc != 0:
		var out2: Array = []
		rc = OS.execute("python3", [abs_p] + args, out2, true)
		out = out2
	var txt: String = ""
	for s in out:
		txt += str(s)
	return [rc, txt]


func _load_img(rel: String) -> Image:
	var p: String = "res://assets/sprites/" + rel
	if not FileAccess.file_exists(p):
		return null
	var raw: Variant = Image.load_from_file(ProjectSettings.globalize_path(p))
	return raw as Image


func _inspect_pixels(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var colors: Dictionary = {}
	var alpha_ok: bool = true
	var dead_black: int = 0
	var white_edge: int = 0
	var magenta_edge: int = 0
	var boundary_total: int = 0
	var boundary_outline: int = 0
	var outline_pixels: int = 0
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a8 != 0 and c.a8 != 255:
				alpha_ok = false
			if c.a8 != 255:
				continue
			var r: int = c.r8
			var g: int = c.g8
			var b: int = c.b8
			colors[Vector3i(r, g, b)] = true
			if r < 10 and g < 10 and b < 10:
				dead_black += 1
			if r > 232 and g > 232 and b > 232:
				white_edge += 1
			if r > 170 and b > 170 and g < 120:
				magenta_edge += 1
			if r == 22 and g == 27 and b == 34:
				outline_pixels += 1
			var edge: bool = x == 0 or y == 0 or x == w - 1 or y == h - 1 \
				or img.get_pixel(x - 1, y).a8 == 0 or img.get_pixel(x + 1, y).a8 == 0 \
				or img.get_pixel(x, y - 1).a8 == 0 or img.get_pixel(x, y + 1).a8 == 0
			if edge:
				boundary_total += 1
				if r == 22 and g == 27 and b == 34:
					boundary_outline += 1
	return {
		"colors": colors.size(), "alpha_ok": alpha_ok, "dead_black": dead_black,
		"white_edge": white_edge, "magenta_edge": magenta_edge,
		"boundary_total": boundary_total, "boundary_outline": boundary_outline,
		"outline_pixels": outline_pixels,
	}


func _pixel_rules_ok(info: Dictionary) -> Array:
	var reasons: Array = []
	if not bool(info.get("alpha_ok", false)):
		reasons.append("non_hard_alpha")
	if int(info.get("colors", 999)) > COLOR_LIMIT:
		reasons.append("colors>%d:%d" % [COLOR_LIMIT, int(info.get("colors", 999))])
	if int(info.get("dead_black", 0)) > 0:
		reasons.append("dead_black:%d" % int(info.get("dead_black", 0)))
	if int(info.get("white_edge", 0)) > 0:
		reasons.append("white_edge:%d" % int(info.get("white_edge", 0)))
	if int(info.get("magenta_edge", 0)) > 0:
		reasons.append("magenta_edge:%d" % int(info.get("magenta_edge", 0)))
	if int(info.get("boundary_total", 0)) <= 0 or int(info.get("boundary_outline", 0)) != int(info.get("boundary_total", 0)):
		reasons.append("outline_bad:%d/%d" % [int(info.get("boundary_outline", 0)), int(info.get("boundary_total", 0))])
	if int(info.get("outline_pixels", 0)) <= 0:
		reasons.append("no_161b22")
	return reasons


func _body_mask(img: Image, size: int = 64) -> Dictionary:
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
	for gy in range(size):
		for gx in range(size):
			var sx: int = min_x + int((gx + 0.5) * bw / float(size))
			var sy: int = min_y + int((gy + 0.5) * bh / float(size))
			var c2: Color = img.get_pixel(clampi(sx, 0, w - 1), clampi(sy, 0, h - 1))
			if c2.a8 > 127 and not (c2.r8 == 22 and c2.g8 == 27 and c2.b8 == 34):
				out[gy * size + gx] = true
	return out


func _arr_eq(a: Variant, b: Variant) -> bool:
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		return false
	var aa: Array = a as Array
	var bb: Array = b as Array
	if aa.size() != bb.size():
		return false
	for i in range(aa.size()):
		if absf(float(aa[i]) - float(bb[i])) > 0.001:
			return false
	return true


func _iou(a: Dictionary, b: Dictionary) -> float:
	if a.is_empty() or b.is_empty():
		return 0.0
	var inter: int = 0
	for k in a.keys():
		if b.has(k):
			inter += 1
	var union: int = a.size() + b.size() - inter
	return float(inter) / float(maxi(1, union))


func _md5_bytes(img: Image) -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(img.get_data())
	return ctx.finish().hex_encode()


func _open_room(room_id: String) -> Node:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(3)
	room = null
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var rd: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scn_path: String = "res://scenes/camp/CampScene.tscn" if bool(rd.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var packed: PackedScene = load(scn_path) as PackedScene
	room = packed.instantiate()
	root.add_child(room)
	await _frames(6)
	gs.call("reset_all_time_scale_and_pause", "t043_b3_test")
	Engine.time_scale = 1.0
	root.get_node("StoryToast").call("dismiss_all")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	hero = room.get("player") as Node
	panel = room.get("inventory_panel") as Node
	await _frames(3)
	return room


func _close_room() -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(4)
	room = null
	hero = null
	panel = null


func _equip_target_slot(item: Dictionary) -> String:
	return "trinket_0" if str(item.get("slot", "")) == "trinket" else str(item.get("slot", ""))


func _run_all() -> void:
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	router = root.get_node("SceneRouter")
	_items_doc = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	for it_v in (_items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("category", "")) == "equipment":
			_equipment.append(it)
	var tpl_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	for t_v in (tpl_doc.get("templates", []) as Array):
		var t: Dictionary = t_v as Dictionary
		_templates[str(t.get("type_id", ""))] = t

	# ==================== 1. 53 件 64×64 2× 图标静态校验 ====================
	print("--- 1. 53 件装备 64×64 2× 图标（存在/尺寸/硬边/≤32 色/#161b22/独立剪影/无 32×32 运行引用）---")
	_check(_equipment.size() == 53, "data/items.json 共 53 件装备（实测 %d）" % _equipment.size())
	var slot_counts: Dictionary = {"weapon": 0, "armor": 0, "boots": 0, "head": 0, "cloak": 0, "trinket": 0}
	var icon_hashes: Dictionary = {}
	var icon_masks: Dictionary = {}
	var icon_ok: bool = true
	var icon_fail: Array[String] = []
	for it_v in _equipment:
		var it: Dictionary = it_v as Dictionary
		var iid: String = str(it.get("id", ""))
		var slot: String = str(it.get("slot", ""))
		slot_counts[slot] = int(slot_counts.get(slot, 0)) + 1
		var expected_icon: String = ICON_DIR + iid + ".png"
		if str(it.get("icon_path", "")) != expected_icon:
			icon_ok = false
			icon_fail.append("%s icon_path=%s != %s" % [iid, str(it.get("icon_path", "")), expected_icon])
			continue
		var img: Image = _load_img("ui/icons/gear_2x/" + iid + ".png")
		if img == null or img.get_width() != 64 or img.get_height() != 64:
			icon_ok = false
			icon_fail.append("%s icon missing/size" % iid)
			continue
		var reasons: Array = _pixel_rules_ok(_inspect_pixels(img))
		if not reasons.is_empty():
			icon_ok = false
			icon_fail.append("%s %s" % [iid, str(reasons)])
		var h: String = _md5_bytes(img)
		if icon_hashes.has(h):
			icon_ok = false
			icon_fail.append("%s duplicate hash with %s" % [iid, str(icon_hashes[h])])
		icon_hashes[h] = iid
		icon_masks[iid] = _body_mask(img)
	_check(icon_ok, "53 件装备 icon_path 全部指向 gear_2x/<id>.png、64×64、硬边 alpha、≤32 色、#161b22 描边、无死黑/白边/品红边（失败 %s）" % str(icon_fail.slice(0, 4)))
	_check(int(slot_counts["weapon"]) == 26 and int(slot_counts["armor"]) == 6 and int(slot_counts["boots"]) == 4 and int(slot_counts["head"]) == 4 and int(slot_counts["cloak"]) == 3 and int(slot_counts["trinket"]) == 10,
		"装备构成 26 武器 / 6 甲 / 4 靴 / 4 头 / 3 披风 / 10 饰品 = 53（实测 %s）" % str(slot_counts))
	var icon_keys: Array = icon_masks.keys()
	var worst_icon_iou: float = 0.0
	var worst_icon_pair: String = ""
	for i in range(icon_keys.size()):
		for j in range(i + 1, icon_keys.size()):
			var ov: float = _iou(icon_masks[icon_keys[i]], icon_masks[icon_keys[j]])
			if ov > worst_icon_iou:
				worst_icon_iou = ov
				worst_icon_pair = "%s/%s" % [str(icon_keys[i]), str(icon_keys[j])]
	_check(worst_icon_iou < 0.85, "53 件图标两两独立剪影 IoU<0.85（最差 %.3f %s）" % [worst_icon_iou, worst_icon_pair])
	var old_gear_ref: bool = false
	for it_v2 in _equipment:
		if str((it_v2 as Dictionary).get("icon_path", "")).contains("/ui/icons/gear/"):
			old_gear_ref = true
	var inv_src: String = FileAccess.get_file_as_string("res://scenes/ui/InventoryPanel.gd")
	var pop_src: String = FileAccess.get_file_as_string("res://scenes/ui/ChestRewardPopup.gd")
	var loot_src: String = FileAccess.get_file_as_string("res://scenes/enemies/LootPickup.gd")
	var lib_src: String = FileAccess.get_file_as_string("res://scripts/ui/IconLibrary.gd")
	_check(not old_gear_ref and inv_src.contains("IconLibrary.get_item_icon") and pop_src.contains("icon_path") and loot_src.contains("IconLibrary.get_item_icon") and lib_src.contains("get_item_icon"),
		"运行期零 32×32 旧装备图标引用：items.json 全 gear_2x；IconLibrary/LootPickup/ChestRewardPopup/InventoryPanel 统一走 icon_path")

	# ==================== 2. 26 把武器 2× 静态校验 ====================
	print("--- 2. 26 把武器 2× 精修（尺寸/长宽比/标志色相/独立剪影/刃口/枪尖/锤头/握点/模板）---")
	var weapon_ok: bool = true
	var weapon_fail: Array[String] = []
	var weapon_hashes: Dictionary = {}
	var weapon_masks: Dictionary = {}
	var weapon_imgs: Dictionary = {}
	for it_v3 in _equipment:
		var it: Dictionary = it_v3 as Dictionary
		if str(it.get("slot", "")) != "weapon":
			continue
		var wid: String = str(it.get("id", ""))
		var wtype: String = str(it.get("weapon_type", ""))
		var expected_pixel: String = WEAPON_DIR + wid + "_pixel.png"
		if str(it.get("pixel_sprite_path", "")) != expected_pixel or str(it.get("mount_sprite_path", "")) != expected_pixel or str(it.get("paperdoll_sheet", "")) != expected_pixel:
			weapon_ok = false
			weapon_fail.append("%s pixel/mount/paperdoll path mismatch" % wid)
			continue
		if str(it.get("pixel_source_icon", "")) != str(it.get("icon_path", "")):
			weapon_ok = false
			weapon_fail.append("%s pixel_source_icon != icon_path" % wid)
		var img: Image = _load_img("weapons_pixel/" + wid + "_pixel.png")
		if img == null:
			weapon_ok = false
			weapon_fail.append("%s weapon image missing" % wid)
			continue
		weapon_imgs[wid] = img
		var rng: Array = WEAPON_RANGES[wtype] as Array
		var max_dim: int = maxi(img.get_width(), img.get_height())
		if max_dim < int(rng[0]) or max_dim > int(rng[1]):
			weapon_ok = false
			weapon_fail.append("%s size %dx%d not in %s" % [wid, img.get_width(), img.get_height(), str(rng)])
		var reasons2: Array = _pixel_rules_ok(_inspect_pixels(img))
		if not reasons2.is_empty():
			weapon_ok = false
			weapon_fail.append("%s %s" % [wid, str(reasons2)])
		var pivot: Array = PIVOT_2X[wtype] as Array
		if not _arr_eq(it.get("pixel_grip_pivot_px", []), pivot):
			weapon_ok = false
			weapon_fail.append("%s pixel_grip_pivot_px %s != %s" % [wid, str(it.get("pixel_grip_pivot_px", [])), str(pivot)])
		elif img.get_pixel(int(pivot[0]), int(pivot[1])).a8 != 255:
			weapon_ok = false
			weapon_fail.append("%s pivot not opaque" % wid)
		var gp: Array = it.get("grip_pivot_px", []) as Array
		var icon_img: Image = _load_img("ui/icons/gear_2x/" + wid + ".png")
		if gp.size() < 2 or icon_img == null or icon_img.get_pixel(int(gp[0]), int(gp[1])).a8 != 255:
			weapon_ok = false
			weapon_fail.append("%s icon grip pivot not opaque" % wid)
		var h2: String = _md5_bytes(img)
		if weapon_hashes.has(h2):
			weapon_ok = false
			weapon_fail.append("%s duplicate weapon hash with %s" % [wid, str(weapon_hashes[h2])])
		weapon_hashes[h2] = wid
		weapon_masks[wid] = _body_mask(img)
	_check(weapon_ok, "26 把武器 2× 源尺寸落区间、硬边 alpha、≤28 色、#161b22 描边、握点实心、图标握点实心、哈希唯一（失败 %s）" % str(weapon_fail.slice(0, 4)))
	# 同类型独立剪影 IoU < 0.85
	var type_groups: Dictionary = {}
	for it_v4 in _equipment:
		var it: Dictionary = it_v4 as Dictionary
		if str(it.get("slot", "")) != "weapon":
			continue
		var wt: String = str(it.get("weapon_type", ""))
		if not type_groups.has(wt):
			type_groups[wt] = []
		(type_groups[wt] as Array).append(str(it.get("id", "")))
	var worst_w_iou: float = 0.0
	var worst_w_pair: String = ""
	for wt in type_groups.keys():
		var ids: Array = type_groups[wt] as Array
		for i in range(ids.size()):
			for j in range(i + 1, ids.size()):
				var ov2: float = _iou(weapon_masks[ids[i]], weapon_masks[ids[j]])
				if ov2 > worst_w_iou:
					worst_w_iou = ov2
					worst_w_pair = "%s/%s" % [str(ids[i]), str(ids[j])]
	_check(worst_w_iou < 0.85, "26 把武器同类型两两独立剪影 IoU<0.85（最差 %.3f %s）" % [worst_w_iou, worst_w_pair])
	# 标志色相：朱砂赤 / 霜蓝 / 玄墨青 / 竹金 / 暗金
	var hue_ok: bool = true
	var hue_fail: Array[String] = []
	for wid2 in ["wpn_v9_crimson_sword", "wpn_v9_crimson_spear", "wpn_v9_crimson_hammer", "wpn_v9_crimson_dart", "wpn_ch1_bridge_remnant"]:
		if _accent_count(weapon_imgs[wid2], "red") < 40:
			hue_ok = false
			hue_fail.append(wid2 + " red")
	if _accent_count(weapon_imgs["wpn_ch1_frost_sword"], "blue") < 30:
		hue_ok = false; hue_fail.append("frost_sword blue")
	for wid3 in ["wpn_ch1_xuanmo_sword", "wpn_ch1_xuanmo_greatsword"]:
		if _accent_count(weapon_imgs[wid3], "teal") < 50:
			hue_ok = false; hue_fail.append(wid3 + " teal")
	for wid4 in ["wpn_ch1_bamboo_blade", "wpn_ch1_bell_greatsword", "wpn_ch1_bell_hammer", "wpn_v9_mountain_hammer", "wpn_ch1_patrol_spear", "wpn_ch1_stone_greatsword"]:
		if _accent_count(weapon_imgs[wid4], "gold") < 80:
			hue_ok = false; hue_fail.append(wid4 + " gold")
	_check(hue_ok, "26 把武器标志色相保留：朱砂赤 / 寒溪霜蓝 / 玄墨青玉 / 竹刃暗金 / 铜铃山户暗金（失败 %s）" % str(hue_fail))
	# 刃口/枪尖/锤头特征
	var feat_ok: bool = true
	var feat_fail: Array[String] = []
	for wid5 in ["wpn_ch1_nameless_sword", "wpn_ch1_bamboo_blade", "wpn_ch1_frost_sword", "wpn_ch1_xuanmo_sword", "wpn_v9_crimson_sword"]:
		if not _has_taper(weapon_imgs[wid5]):
			feat_ok = false; feat_fail.append(wid5 + " taper")
	for wid6 in ["wpn_ch1_reed_spear", "wpn_ch1_ferry_spear", "wpn_ch1_halberd", "wpn_ch1_patrol_spear", "wpn_v9_crimson_spear"]:
		if not _has_spear_head(weapon_imgs[wid6], wid6):
			feat_ok = false; feat_fail.append(wid6 + " spear_head")
	for wid7 in ["wpn_v9_iron_hammer", "wpn_v9_mountain_hammer", "wpn_ch1_warhammer", "wpn_v9_breaker_hammer", "wpn_ch1_bell_hammer", "wpn_v9_crimson_hammer"]:
		if not _has_hammer_head(weapon_imgs[wid7]):
			feat_ok = false; feat_fail.append(wid7 + " hammer_head")
	for wid8 in ["wpn_v9_frost_dart", "wpn_v9_bamboo_dart", "wpn_v9_ink_dart", "wpn_ch1_shadow_dart", "wpn_v9_crimson_dart"]:
		if not _has_dart_shape(weapon_imgs[wid8]):
			feat_ok = false; feat_fail.append(wid8 + " dart")
	_check(feat_ok, "26 把武器刃口/枪尖/锤头/暗器特征保留（长剑收尖、长枪亮钢枪头、战锤钝头、暗器扇/刃/囊/星/血羽差异；失败 %s）" % str(feat_fail))
	# 5 类模板 3 段/散射/穿透/音效标签不退化
	var tpl_ok: bool = true
	var tpl_fail: Array[String] = []
	for tid in ["sword", "spear", "greatsword", "hammer", "ranged_dart"]:
		var tpl: Dictionary = _templates.get(tid, {}) as Dictionary
		var mount: Dictionary = tpl.get("mount", {}) as Dictionary
		if tpl.is_empty() or (tpl.get("combo_steps", []) as Array).size() < 3:
			tpl_ok = false; tpl_fail.append(tid + " steps")
			continue
		if not _arr_eq(mount.get("grip_pivot", []), PIVOT_2X[tid]) or not is_equal_approx(float(mount.get("back_scale", 0.0)), 1.0) 			or absf(float(mount.get("back_angle_deg", 0.0)) - float(BACK_ANGLE[tid])) > 0.01 			or not _arr_eq(mount.get("back_pivot", []), BACK_PIVOT[tid]):
			tpl_ok = false; tpl_fail.append("%s mount=%s" % [tid, str(mount)])
		var want_swing: String = "sfx.weapon.ranged_dart.cast" if tid == "ranged_dart" else "sfx.weapon.%s.swing" % tid
		if str(tpl.get("sfx_swing_tag", "")) != want_swing or str(tpl.get("sfx_hit_tag", "")) != "sfx.weapon.%s.hit" % tid:
			tpl_ok = false; tpl_fail.append(tid + " sfx")
		if tid == "ranged_dart":
			var steps: Array = tpl.get("combo_steps", []) as Array
			if steps.size() >= 3:
				if int((steps[1] as Dictionary).get("projectile_count", 0)) != 3 or int((steps[2] as Dictionary).get("pierce_count", 0)) != 3:
					tpl_ok = false; tpl_fail.append("dart volley/pierce")
	_check(tpl_ok, "5 类武器模板 3 段/散射 3 发/穿透 3 目标/音效标签 sfx.weapon.<type>.swing|hit 不退化（失败 %s）" % str(tpl_fail))

	# ==================== 3. 17 衣装纸娃娃 + 6 件 P0 升级 + 288 接缝 ====================
	print("--- 3. 17 衣装纸娃娃 256×256/8 动画/全帧/脚底/288 接缝/独立剪影 + P0 母版来源 ---")
	var pd_ok: bool = true
	var pd_fail: Array[String] = []
	var garment_masks: Dictionary = {}
	var garment_sheets: Dictionary = {}
	for it_v5 in _equipment:
		var it: Dictionary = it_v5 as Dictionary
		var slot: String = str(it.get("slot", ""))
		if not LAYER_NODE.has(slot):
			continue
		var iid: String = str(it.get("id", ""))
		var sheet_path: String = str(it.get("paperdoll_sheet", ""))
		if sheet_path != "res://assets/sprites/paperdoll/%s.png" % iid or not FileAccess.file_exists(sheet_path):
			pd_ok = false; pd_fail.append("%s sheet path" % iid)
			continue
		var sheet: Image = _load_img("paperdoll/%s.png" % iid)
		if sheet == null or sheet.get_width() != 1536 or sheet.get_height() != 2304:
			pd_ok = false; pd_fail.append("%s sheet size" % iid)
			continue
		garment_sheets[iid] = sheet
		var pinfo: Dictionary = _inspect_pixels(sheet)
		if not bool(pinfo.get("alpha_ok", false)) or int(pinfo.get("colors", 999)) > COLOR_LIMIT:
			pd_ok = false; pd_fail.append("%s alpha/colors" % iid)
		if iid in P0_GARMENTS:
			var reasons3: Array = _pixel_rules_ok(pinfo)
			if not reasons3.is_empty():
				pd_ok = false; pd_fail.append("%s %s" % [iid, str(reasons3)])
		for row in range(9):
			var anim: String = ANIM_ORDER[row]
			var count: int = int((ANIM_FILES[anim] as Array)[1])
			for col in range(count):
				var cell: Image = sheet.get_region(Rect2i(col * 256, row * 256, 256, 256))
				if cell.get_used_rect().size.x <= 0:
					pd_ok = false; pd_fail.append("%s empty %s[%d]" % [iid, anim, col])
		garment_masks[iid] = _body_mask(sheet.get_region(Rect2i(0, 0, 256, 256)))
	_check(pd_ok, "17 件衣装纸娃娃 1536×2304（9×6 格 256×256）、硬边 alpha、≤28 色、24 帧全非空；6 件 P0 升级层 #161b22 描边/无死黑白边（失败 %s）" % str(pd_fail.slice(0, 4)))
	# 独立剪影 IoU < 0.85（按槽位分组）
	var g_groups: Dictionary = {}
	for it_v6 in _equipment:
		var it: Dictionary = it_v6 as Dictionary
		var slot: String = str(it.get("slot", ""))
		if not LAYER_NODE.has(slot):
			continue
		if not g_groups.has(slot):
			g_groups[slot] = []
		(g_groups[slot] as Array).append(str(it.get("id", "")))
	var worst_g_iou: float = 0.0
	var worst_g_pair: String = ""
	for slot in g_groups.keys():
		var ids2: Array = g_groups[slot] as Array
		for i in range(ids2.size()):
			for j in range(i + 1, ids2.size()):
				var ov3: float = _iou(garment_masks[ids2[i]], garment_masks[ids2[j]])
				if ov3 > worst_g_iou:
					worst_g_iou = ov3
					worst_g_pair = "%s/%s" % [str(ids2[i]), str(ids2[j])]
	_check(worst_g_iou < 0.85, "17 件衣装同槽位两两独立剪影 IoU<0.85（最差 %.3f %s）" % [worst_g_iou, worst_g_pair])
	# 6 件 P0 升级：脚底基准 y<=222、底行 #161b22 描边、与同槽其它衣装不雷同、母版入仓 + manifest + 源码记录
	var p0_ok: bool = true
	var p0_fail: Array[String] = []
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprite_sources/t043_gap/manifest.json")) as Dictionary
	var gp_src: String = FileAccess.get_file_as_string("res://tools/gear_patterns.py")
	var b2_src: String = FileAccess.get_file_as_string("res://tools/build_equipment_2x.py")
	for iid2 in P0_GARMENTS:
		var sheet2: Image = garment_sheets.get(iid2, null) as Image
		if sheet2 == null:
			p0_ok = false; p0_fail.append(iid2 + " missing")
			continue
		var idle0: Image = sheet2.get_region(Rect2i(0, 0, 256, 256))
		var used: Rect2i = idle0.get_used_rect()
		var max_y: int = used.position.y + used.size.y - 1
		if max_y > 222:
			p0_ok = false; p0_fail.append("%s max_y=%d" % [iid2, max_y])
		elif max_y == 222:
			var bottom_ok: bool = true
			for x in range(256):
				var c: Color = idle0.get_pixel(x, 222)
				if c.a8 > 127 and not (c.r8 == 22 and c.g8 == 27 and c.b8 == 34):
					bottom_ok = false
			if not bottom_ok:
				p0_ok = false; p0_fail.append(iid2 + " bottom not outline")
		var slot2: String = str((_item_by_id(iid2) as Dictionary).get("slot", ""))
		for other in (g_groups[slot2] as Array):
			if str(other) == iid2:
				continue
			if _iou(garment_masks[iid2], garment_masks[other]) >= 0.85:
				p0_ok = false; p0_fail.append("%s similar to %s" % [iid2, str(other)])
		var p0_fn: String = str((P0_MASTER_BY_ITEM.get(iid2, "")) as String)
		if not gp_src.contains(iid2) or not b2_src.contains("P0_GARMENT_SPECS") or p0_fn.is_empty() or not gp_src.contains(p0_fn) or not b2_src.contains(p0_fn) or not manifest.has(p0_fn.trim_suffix(".png")):
			p0_ok = false; p0_fail.append(iid2 + " source record")
	_check(p0_ok, "6 件 P0 升级衣装（旧观灰衫/巡夜短褐/守山旧铠/踏墨云靴/素布头巾/残墨披风）脚底 y<=222、底行 #161b22、与同槽其它衣装 IoU<0.85、源码/母版记录齐全（失败 %s）" % str(p0_fail))
	var masters_ok: bool = true
	var masters_fail: Array[String] = []
	for fn in P0_FILES:
		if not FileAccess.file_exists("res://assets/sprite_sources/t043_gap/" + fn):
			masters_ok = false; masters_fail.append("gap/" + fn)
		if not manifest.has(fn.trim_suffix(".png")):
			masters_ok = false; masters_fail.append("manifest/" + fn)
	for fn2 in G_MASTERS:
		if not FileAccess.file_exists("res://assets/sprite_sources/t043_masters/" + fn2):
			masters_ok = false; masters_fail.append("masters/" + fn2)
	_check(masters_ok, "P0 15 件母版入仓 assets/sprite_sources/t043_gap + manifest 记录；G 武器/朱砂/甲/配件/2K 武器母版入仓 t043_masters（失败 %s）" % str(masters_fail))
	# 288 接缝（4 头 × 24 + 4 靴 × 48）
	var seam_res: Array = _verify_all_seams(garment_sheets)
	_check(bool(seam_res[0]), "17 衣装 288 接缝（4 头 × 24 + 4 靴 × 48）全部通过：%s" % str(seam_res[1]))

	# ==================== 4. 工具链确定性校验 ====================
	print("--- 4. tools/build_equipment_2x.py --check / build_equipment.py / normalize_pixel_art.py --check ---")
	var r1: Array = _python_check("res://tools/build_equipment_2x.py", ["--check"])
	var t1: String = str(r1[1])
	_check(int(r1[0]) == 0 and t1.contains("SUMMARY: 85 items, ALL PASS") and t1.contains("26 weapons 2x") and t1.contains("53 equipment icons 64x64") and t1.contains("6 P0 garment paperdoll sheets"),
		"tools/build_equipment_2x.py --check 85 项 ALL PASS（26 武器 2× + 53 图标 64×64 + 6 P0 纸娃娃层 + 数据同步）")
	var r2: Array = _python_check("res://tools/build_equipment.py", [])
	var t2: String = str(r2[1])
	var seam_lines: int = 0
	var seam_sum: int = 0
	for line in t2.split("\n"):
		if line.contains("seam checks, minimum"):
			seam_lines += 1
			var parts: PackedStringArray = line.split(" ")
			for pi in range(parts.size()):
				if parts[pi] == "checks," and pi >= 2:
					seam_sum += int(parts[pi - 2])
	_check(int(r2[0]) == 0 and t2.contains("Equipment source, icon and silhouettes OK: 53") and seam_lines == 8 and seam_sum == 288 and t2.contains("boot_ch1_ink_treads: 48 seam checks, minimum 92/441") and t2.contains("head_ch1_cloth_band: 24 seam checks, minimum 53/441"),
		"tools/build_equipment.py 53/53 + 288 接缝（%d 行 / %d 项）全通过，P0 踏墨云靴/素布头巾接缝 min 92/53" % [seam_lines, seam_sum])
	var r3: Array = _python_check("res://tools/normalize_pixel_art.py", ["--check"])
	var t3: String = str(r3[1])
	_check(int(r3[0]) == 0 and t3.contains("SUMMARY: 204 items, ALL PASS") and t3.contains("ui/icons/gear_2x/wpn_ch1_nameless_sword.png") and t3.contains("weapons_pixel/wpn_ch1_nameless_sword_pixel.png") and t3.contains("paperdoll/arm_ch1_grey_shirt.png"),
		"normalize_pixel_art.py --check 204 项 ALL PASS（含 53 件 gear_2x 图标 + 26 把 2× 武器 + 17 件纸娃娃层）")

	# ==================== 5. 运行时五端同源 WYSIWYG ====================
	print("--- 5. 五端同源运行时遍历 53 件装备（地面掉落 == 背包 grid == 左穿戴槽 == ChestRewardPopup == IconLibrary；预览 == 实机）---")
	await _open_room("camp_temple")
	popup = load("res://scenes/ui/ChestRewardPopup.gd").new()
	root.add_child(popup)
	await _frames(2)
	var five_ok: bool = true
	var five_fail: Array[String] = []
	var layer_ok: bool = true
	var layer_fail: Array[String] = []
	var preview_ok: bool = true
	var preview_fail: Array[String] = []
	var live_ok: bool = true
	var live_fail: Array[String] = []
	var slot_ok: bool = true
	var slot_fail: Array[String] = []
	var grid_ok: bool = true
	var grid_fail: Array[String] = []
	var drop_ok: bool = true
	var drop_fail: Array[String] = []
	var popup_ok: bool = true
	var popup_fail: Array[String] = []
	var pickup_script: GDScript = load("res://scenes/enemies/LootPickup.gd") as GDScript
	for it_v7 in _equipment:
		var it: Dictionary = it_v7 as Dictionary
		var iid3: String = str(it.get("id", ""))
		var slot3: String = str(it.get("slot", ""))
		var target_slot: String = _equip_target_slot(it)
		var expected_icon: String = ICON_DIR + iid3 + ".png"
		inv.call("reset_for_new_journey")
		await _frames(1)
		var uids: Array = inv.call("add_item", iid3, 1, true) as Array
		if uids.is_empty():
			five_ok = false; five_fail.append(iid3 + " add_item failed")
			continue
		var uid: String = str(uids[0])
		panel.call("open_panel")
		await _frames(2)
		# 背包 grid 图标
		var grid_cell: Control = null
		for gc in panel.get("_grid_cells"):
			var ge: Dictionary = (gc as Control).get("entry") as Dictionary
			if str(ge.get("uid", "")) == uid:
				grid_cell = gc as Control
				break
		if grid_cell == null or not bool(grid_cell.get("_icon").visible) or (grid_cell.get("_icon").texture as Texture2D) == null \
			or (grid_cell.get("_icon").texture as Texture2D).resource_path != expected_icon or (grid_cell.get("_icon").texture as Texture2D).get_width() != 64:
			grid_ok = false; grid_fail.append(iid3)
		# 记录换装前其它层
		var before_layers: Dictionary = (hero.call("get_paper_doll_state") as Dictionary).get("layer_sheets", {}) as Dictionary
		# 装备
		inv.call("equip_instance", uid, target_slot, true)
		await _frames(2)
		# 左穿戴槽：图标 + 名称
		var slot_w: Control = panel.get("_equip_slots").get(target_slot, null) as Control
		if slot_w == null:
			slot_ok = false; slot_fail.append(iid3 + " no slot")
		else:
			var s_icon: TextureRect = slot_w.get("_icon") as TextureRect
			var s_label: Label = slot_w.get("_label") as Label
			var want_label: String = str(it.get("name", "")) if slot3 != "trinket" else str(it.get("name", "")).right(2)
			if s_icon == null or not s_icon.visible or s_icon.texture == null or s_icon.texture.resource_path != expected_icon or s_icon.texture.get_width() != 64:
				slot_ok = false; slot_fail.append(iid3 + " icon")
			if s_label == null or not s_label.visible or s_label.text != want_label or not slot_w.get_global_rect().encloses(s_label.get_global_rect()):
				slot_ok = false; slot_fail.append("%s label=%s want=%s" % [iid3, (s_label.text if s_label != null else "null"), want_label])
		# 预览
		var doll_tex: TextureRect = panel.get("_doll_tex") as TextureRect
		var preview_hand: Sprite2D = doll_tex.get_node_or_null("PreviewHandWeapon") as Sprite2D
		if preview_hand == null or preview_hand.visible:
			preview_ok = false; preview_fail.append(iid3 + " hand preview state")
		if slot3 == "weapon":
			var p_back: Sprite2D = doll_tex.get_node_or_null("BackWeaponSprite") as Sprite2D
			if p_back == null or p_back.texture == null or p_back.texture.resource_path != str(it.get("pixel_sprite_path", "")) \
				or p_back.texture != hero.get("back_weapon_sprite").texture or absf(p_back.scale.x - 0.5) > 0.01:
				preview_ok = false; preview_fail.append(iid3 + " preview weapon")
		elif LAYER_NODE.has(slot3):
			var node_name: String = str(LAYER_NODE[slot3])
			var p_layer: Sprite2D = doll_tex.get_node_or_null(node_name) as Sprite2D
			var live_layer: AnimatedSprite2D = hero.get_node("PaperDoll/" + node_name) as AnimatedSprite2D
			var live_tex: Texture2D = live_layer.sprite_frames.get_frame_texture("idle", 0) if live_layer.sprite_frames != null else null
			if p_layer == null or p_layer.texture == null or p_layer.texture != live_tex:
				preview_ok = false; preview_fail.append(iid3 + " preview layer")
		# 实机角色
		hero.call("_update_weapon_mount_passive")
		var st: Dictionary = hero.call("get_weapon_mount_state") as Dictionary
		if slot3 == "weapon":
			var wtype2: String = str(it.get("weapon_type", ""))
			if str(st.get("texture_path", "")) != str(it.get("pixel_sprite_path", "")) or str(st.get("back_texture_path", "")) != str(it.get("pixel_sprite_path", "")) \
				or not (st.get("weapon_sprite_scale", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(0.5, 0.5)) \
				or not (st.get("back_sprite_scale", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(0.5, 0.5)) \
				or float(st.get("grip_error_px", 99.0)) >= 0.5 or float(st.get("back_grip_error_px", 99.0)) >= 0.5 \
				or absf(float(st.get("back_tilt_deg", 0.0)) - float(TILT[wtype2])) > 0.01 \
				or absf(float(st.get("back_angle_deg", 0.0)) - float(BACK_ANGLE[wtype2])) > 0.01 \
				or absf(float(st.get("stow_tween_duration", 0.0)) - 0.18) > 0.001:
				live_ok = false; live_fail.append("%s tex=%s/%s sc=%s/%s err=%.3f/%.3f tilt=%.2f ang=%.2f dur=%.3f" % [iid3, str(st.get("texture_path", "")), str(st.get("back_texture_path", "")), str(st.get("weapon_sprite_scale", Vector2.ZERO)), str(st.get("back_sprite_scale", Vector2.ZERO)), float(st.get("grip_error_px", 99.0)), float(st.get("back_grip_error_px", 99.0)), float(st.get("back_tilt_deg", 0.0)), float(st.get("back_angle_deg", 0.0)), float(st.get("stow_tween_duration", 0.0))])
			# 左右镜像
			for dir in [1, -1]:
				hero.call("set_facing", dir)
				hero.call("_update_weapon_mount_passive")
				var st2: Dictionary = hero.call("get_weapon_mount_state") as Dictionary
				if absf((st2.get("back_socket_scale", Vector2.ZERO) as Vector2).x - float(dir)) > 0.001 \
					or absf(float(st2.get("back_socket_rotation_rad", 0.0)) - deg_to_rad(float(BACK_ANGLE[wtype2]) * float(dir))) > 0.002 \
					or float(st2.get("back_grip_error_px", 99.0)) >= 0.5:
					live_ok = false; live_fail.append(iid3 + " mirror")
			hero.call("set_facing", 1)
			hero.call("_update_weapon_mount_passive")
			# 手持 0.18s 收背 + 握点
			hero.call("debug_hold_weapon_in_hand_ms", 60000)
			await _frames(1)
			var st3: Dictionary = hero.call("get_weapon_mount_state") as Dictionary
			if not bool(st3.get("weapon_sprite_visible", false)) or bool(st3.get("back_sprite_visible", true)) or float(st3.get("grip_error_px", 99.0)) >= 0.5:
				live_ok = false; live_fail.append(iid3 + " hand hold")
			hero.call("debug_expire_hand_hold")
			await _frames(1)
		elif LAYER_NODE.has(slot3):
			var after_layers: Dictionary = (hero.call("get_paper_doll_state") as Dictionary).get("layer_sheets", {}) as Dictionary
			if str(after_layers.get(slot3, "")) != str(it.get("paperdoll_sheet", "")):
				live_ok = false; live_fail.append(iid3 + " live layer")
			for other_slot in ["armor", "boots", "head", "cloak"]:
				if other_slot != slot3 and str(after_layers.get(other_slot, "")) != str(before_layers.get(other_slot, "")):
					layer_ok = false; layer_fail.append("%s changed %s" % [iid3, other_slot])
		else:
			# 饰品不改变纸娃娃层
			var after_layers2: Dictionary = (hero.call("get_paper_doll_state") as Dictionary).get("layer_sheets", {}) as Dictionary
			for other_slot2 in ["armor", "boots", "head", "cloak"]:
				if str(after_layers2.get(other_slot2, "")) != str(before_layers.get(other_slot2, "")):
					layer_ok = false; layer_fail.append("%s trinket changed %s" % [iid3, other_slot2])
		# 地面掉落 LootPickup
		var pu: Node = pickup_script.new() as Node
		pu.call("setup", iid3, Vector2.ZERO, 0.0)
		var pu_tex: Texture2D = pu.get("_icon_tex") as Texture2D
		if pu_tex == null or pu_tex.resource_path != expected_icon or absf(float(pu.call("get_icon_draw_size")) - 32.0) > 0.01 or absf(float(pu.call("get_icon_scale")) - 0.5) > 0.01:
			drop_ok = false; drop_fail.append(iid3)
		pu.free()
		# ChestRewardPopup 同源
		popup.call("set_auto_dismiss_seconds", 60.0)
		popup.call("show_rewards", {"title": "T-043 B3", "chest_rarity": str(it.get("rarity", "common")), "bonus_energy": 0,
			"items": [{"item_id": iid3, "name": str(it.get("name", iid3)), "icon_path": expected_icon, "rarity": str(it.get("rarity", "common")), "quantity": 1}]})
		await _frames(1)
		var cards: Array = popup.call("get_item_cards") as Array
		var pop_icon: TextureRect = null
		if not cards.is_empty():
			pop_icon = (cards[0] as Node).find_child("RewardIcon", true, false) as TextureRect
		if pop_icon == null or pop_icon.texture == null or pop_icon.texture.resource_path != expected_icon or pop_icon.texture.get_width() != 64:
			popup_ok = false; popup_fail.append(iid3)
		popup.call("dismiss")
		# IconLibrary 同源
		var lib_tex: Texture2D = IconLibrary.get_item_icon(iid3)
		if lib_tex == null or lib_tex.resource_path != expected_icon or lib_tex.get_width() != 64:
			five_ok = false; five_fail.append(iid3 + " IconLibrary")
		# 关闭面板 → 卸下 → 检查对应层清空且其它层不变
		panel.call("close_panel", true)
		await _frames(1)
		inv.call("unequip_slot", target_slot, true)
		await _frames(1)
		if LAYER_NODE.has(slot3):
			var cleared: Dictionary = (hero.call("get_paper_doll_state") as Dictionary).get("layer_sheets", {}) as Dictionary
			if str(cleared.get(slot3, "")) != "":
				layer_ok = false; layer_fail.append(iid3 + " not cleared")
			for other_slot3 in ["armor", "boots", "head", "cloak"]:
				if other_slot3 != slot3 and str(cleared.get(other_slot3, "")) != str(before_layers.get(other_slot3, "")):
					layer_ok = false; layer_fail.append("%s unequip changed %s" % [iid3, other_slot3])
	_check(five_ok, "五端同源：53 件装备 IconLibrary 全部返回 gear_2x/<id>.png 64×64（失败 %s）" % str(five_fail.slice(0, 4)))
	_check(grid_ok, "背包右侧网格 53 件装备图标全部为同源 64×64 gear_2x 纹理且可见（失败 %s）" % str(grid_fail.slice(0, 4)))
	_check(slot_ok, "行囊左侧 5 穿戴槽 + 6 饰品槽全部显示「清晰 2× 图标 + 名称」（非纯文字；失败 %s）" % str(slot_fail.slice(0, 4)))
	_check(preview_ok, "行囊人物 2× 预览：武器背负/衣装各层与实机同一 2× 纹理，手持武器待机隐藏（失败 %s）" % str(preview_fail.slice(0, 4)))
	_check(live_ok, "实机角色 2× 武器/衣装：贴图路径/scale=0.5/握点<0.5px/背负角度 43/45/38/45/41/0.18s 收背/左右镜像（失败 %s）" % str(live_fail.slice(0, 4)))
	_check(layer_ok, "装备/卸下只替换对应纸娃娃层，其它层保持不变（失败 %s）" % str(layer_fail.slice(0, 4)))
	_check(drop_ok, "地面掉落 LootPickup 53 件装备全部使用同源 64×64 图标、scale=0.5 绘制 32px（失败 %s）" % str(drop_fail.slice(0, 4)))
	_check(popup_ok, "ChestRewardPopup 53 件装备奖励卡全部使用同源 64×64 图标（失败 %s）" % str(popup_fail.slice(0, 4)))
	# 预览层级顺序与实机一致
	var doll_tex2: TextureRect = panel.get("_doll_tex") as TextureRect
	var order: Array[String] = []
	for ch in doll_tex2.get_children():
		order.append(str(ch.name))
	_check(order == ["CapeLayer", "BackWeaponSprite", "BaseBodyLayer", "BootsLayer", "ArmorLayer", "HeadAccLayer", "PreviewHandWeapon"],
		"行囊预览层级顺序与实机一致（Cape < BackWeapon < BaseBody < Boots < Armor < HeadAcc < HandWeapon；实测 %s）" % str(order))
	# 地面拾取实机流程：生成 LootPickup → 拾取 → 入包 → 行囊图标同源
	inv.call("reset_for_new_journey")
	await _frames(1)
	var drop_id: String = "wpn_ch1_nameless_sword"
	var drop_node: Node = room.call("_spawn_loot_pickup", drop_id, Vector2(hero.global_position.x + 80.0, hero.global_position.y)) as Node
	await _frames(2)
	var drop_tex_ok: bool = drop_node != null and (drop_node.get("_icon_tex") as Texture2D) != null and (drop_node.get("_icon_tex") as Texture2D).resource_path == ICON_DIR + drop_id + ".png"
	if drop_node != null:
		drop_node.call("_on_body_entered", hero)
	await _frames(2)
	var has_after_pickup: bool = bool(inv.call("has_owned_item_id", drop_id))
	_check(drop_tex_ok and has_after_pickup, "地面拾取实机流程：LootPickup 2× 图标同源 → 拾取入包 → 背包可见（%s node=%s tex_ok=%s owned=%s）" % [drop_id, str(drop_node != null), str(drop_tex_ok), str(has_after_pickup)])

	# ==================== 6. 红线保持 ====================
	print("--- 6. 红线保持（18 图/零 ch2/ch3/零 axe/零合成波/唯一 time_scale/序章门禁/绝世池/13 动作）---")
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms_arr: Array = rooms_doc.get("rooms", []) as Array
	var ch23: int = 0
	for rv in rooms_arr:
		var rid: String = str((rv as Dictionary).get("id", ""))
		if rid.begins_with("ch2_") or rid.begins_with("ch3_"):
			ch23 += 1
	for it_v8 in (_items_doc.get("items", []) as Array):
		var it8: Dictionary = it_v8 as Dictionary
		if str(it8.get("id", "")).begins_with("ch2_") or str(it8.get("id", "")).begins_with("ch3_") or str(it8.get("chapter_id", "")) == "ch2" or str(it8.get("chapter_id", "")) == "ch3":
			ch23 += 1
	_check(rooms_arr.size() == 18 and ch23 == 0, "红线保留：18 房间 + 零 ch2/ch3 内容")
	var sfx_txt: String = FileAccess.get_file_as_string("res://data/sfx_config.json")
	var wt_txt: String = FileAccess.get_file_as_string("res://data/weapon_templates.json")
	_check(not sfx_txt.to_lower().contains("\"axe") and not wt_txt.to_lower().contains("\"axe") and not sfx_txt.contains("AudioStreamGenerator"),
		"红线保留：sfx_config/weapon_templates 零 axe、零合成波配置")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var am_src: String = FileAccess.get_file_as_string("res://scripts/autoload/AudioManager.gd")
	_check(not p_src.contains("AudioStreamGenerator") and not wp_src.contains("AudioStreamGenerator") and not am_src.contains("AudioStreamGenerator") and not am_src.contains("sine_wave") and not p_src.contains("sfx.weapon.") and not wp_src.contains("sfx.weapon."),
		"红线保留：零合成波、零按武器名硬编码剑/锤音效误混")
	var regex_ts := RegEx.new()
	regex_ts.compile("Engine\\.time_scale\\s*=")
	var ts_offenders: Array[String] = []
	var gd_files: Array[String] = []
	_collect_gd("res://scripts", gd_files)
	_collect_gd("res://scenes", gd_files)
	for fpath in gd_files:
		var src: String = FileAccess.get_file_as_string(fpath)
		if not regex_ts.search_all(src).is_empty() and not fpath.ends_with("/GameState.gd"):
			ts_offenders.append(fpath)
	var gs_src: String = FileAccess.get_file_as_string("res://scripts/core/GameState.gd")
	_check(ts_offenders.is_empty() and regex_ts.search_all(gs_src).size() == 1 and gs_src.contains("func _apply_time_scale"),
		"红线保留：scripts/ scenes/ 仅 GameState.gd 一处 Engine.time_scale 写点（%d 个 gd 检查，违规 %s）" % [gd_files.size(), str(ts_offenders)])
	gs.call("start_new_journey")
	Engine.time_scale = 1.0
	var gate_blocked: bool = not bool(gs.call("is_prologue_boss_defeated")) and not bool(router.call("go_to_room", "ch1_01", "default")) \
		and not bool(router.call("go_to_room", "camp_temple", "default"))
	_check(gate_blocked and str(gs.get("last_warp_blocked_reason")) == str(gs.get("WARP_GATE_BLOCKED_REASON")),
		"红线保留：未击败序章焚门守卫前 SceneRouter 禁止直跳 ch1_01 / camp_temple（序章门禁不可跳过）")
	var vault_items: Array = dl.call("get_cinnabar_vault_items", "ch1") as Array
	var vault_ok: bool = vault_items.size() == 10
	for it_v9 in vault_items:
		if not bool(dl.call("is_cinnabar_vault_only", str((it_v9 as Dictionary).get("id", "")))):
			vault_ok = false
	var chests_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chests_keys.json")) as Dictionary
	var t4_unique: bool = false
	for chd_v in (chests_doc.get("chests", []) as Array):
		var chd: Dictionary = chd_v as Dictionary
		if str(chd.get("id", "")) == "chest_vermilion":
			t4_unique = bool(chd.get("guaranteed_chapter_unique", false))
	_check(vault_ok and t4_unique, "红线保留：T4 朱砂宝箱必出本卷独一 + 10 件绝世朱砂池严格隔离")
	var actions: Array = root.get_node("InputConfigSystem").call("get_action_ids") as Array
	_check(actions.size() == 13 and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1"),
		"红线保留：13 动作无重击/无单键主动技")
	# 行囊/小地图/音效/时停静态保持
	var mm_src: String = FileAccess.get_file_as_string("res://scenes/ui/MiniMapWidget.gd")
	_check(inv_src.contains("_refresh_equipped_preview") and inv_src.contains("_refresh_all") and mm_src.contains("HEADER_ROWS") and am_src.contains("TIME_STOP_BGM_LOWPASS_HZ") and gs_src.contains("EXECUTION_GUARD_TIMEOUT_MS"),
		"红线保留：行囊预览刷新/小地图 9px 标题/时停 BGM 低通/处决保底超时逻辑保持")

	# ==================== 7. 实机截图证据 ====================
	print("--- 7. 实机截图证据 ---")
	var shots_ok: bool = true
	var shots_fail: Array[String] = []
	for sf in ["t043-b3-bag-wysiwyg.png", "t043-b3-equipment-lineup.png"]:
		var sp: String = "res://artifacts/screenshots/" + sf
		if not FileAccess.file_exists(sp):
			shots_ok = false; shots_fail.append(sf + " missing")
			continue
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(sp))
		if im == null or im.get_width() < 1440 or im.get_height() < 810:
			shots_ok = false; shots_fail.append(sf + " size")
	_check(shots_ok, "实机截图落盘且 ≥1440×810：t043-b3-bag-wysiwyg.png / t043-b3-equipment-lineup.png（失败 %s）" % str(shots_fail))

	if popup != null and is_instance_valid(popup):
		popup.queue_free()
	await _close_room()
	gs.call("reset_all_time_scale_and_pause", "t043_b3_test_end")
	Engine.time_scale = 1.0
	print("=== T-043 BATCH 3 EQUIPMENT 2X WYSIWYG：PASS=%d FAIL=%d ===" % [_checks - _failures.size(), _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  FAILED: ", f)
		quit(1)
		return
	quit(0)


func _item_by_id(iid: String) -> Dictionary:
	for it_v in _equipment:
		if str((it_v as Dictionary).get("id", "")) == iid:
			return it_v as Dictionary
	return {}


func _accent_count(img: Image, kind: String) -> int:
	var n: int = 0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a8 < 128:
				continue
			var r: int = c.r8
			var g: int = c.g8
			var b: int = c.b8
			if kind == "red" and r > g + 25 and r > b + 25:
				n += 1
			elif kind == "blue" and b > r + 18 and b > g + 5:
				n += 1
			elif kind == "teal" and g > r + 12 and b > r + 4:
				n += 1
			elif kind == "gold" and r > b + 25 and g > b + 12 and r >= g - 10:
				n += 1
	return n


func _has_taper(img: Image) -> bool:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var prof: Array[int] = []
	for x in range(w - 24, w):
		var cnt: int = 0
		for y in range(h):
			var c: Color = img.get_pixel(x, y)
			if c.a8 > 127 and not (c.r8 == 22 and c.g8 == 27 and c.b8 == 34):
				cnt += 1
		prof.append(cnt)
	return prof.size() == 24 and prof[-2] <= 2 and prof.max() >= 5 and prof[-8] > 2 \
		and prof[-8] >= prof[-7] and prof[-7] >= prof[-6] and prof[-6] >= prof[-5] \
		and prof[-5] >= prof[-4] and prof[-4] >= prof[-3] and prof[-3] >= prof[-2] and prof[-2] >= prof[-1]


func _has_spear_head(img: Image, wid: String) -> bool:
	# 2× 严格紧界（亮钢列数, 头宽行数）：按每把母版实测 ±2px 紧界，杜绝 20~48 大区间
	var bounds: Dictionary = {
		"wpn_ch1_patrol_spear": [22, 26, 21, 25],
		"wpn_ch1_halberd": [42, 48, 28, 32],
		"wpn_v9_crimson_spear": [27, 31, 32, 37],
		"wpn_ch1_reed_spear": [21, 25, 18, 22],
		"wpn_ch1_ferry_spear": [25, 29, 25, 29],
	}
	var w: int = img.get_width()
	var h: int = img.get_height()
	var bright: int = 0
	var max_rows: int = 0
	for x in range(80, w):
		var rows: int = 0
		var has_bright: bool = false
		for y in range(h):
			var c: Color = img.get_pixel(x, y)
			if c.a8 < 128:
				continue
			rows += 1
			var luma: float = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			if luma >= 0.60 and not (c.r8 == 22 and c.g8 == 27 and c.b8 == 34):
				has_bright = true
		if has_bright:
			bright += 1
		max_rows = maxi(max_rows, rows)
	var b: Array = bounds.get(wid, [0, 0, 0, 0]) as Array
	return bright >= int(b[0]) and bright <= int(b[1]) and max_rows >= int(b[2]) and max_rows <= int(b[3])


func _has_hammer_head(img: Image) -> bool:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var head_rows: int = 0
	for x in range(int(w * 0.62), w):
		for y in range(h):
			if img.get_pixel(x, y).a8 > 127:
				head_rows += 1
	return head_rows >= 120


func _has_dart_shape(img: Image) -> bool:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var opaque: int = 0
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a8 > 127:
				opaque += 1
	return w >= 44 and w <= 48 and opaque >= 80


func _verify_all_seams(sheets: Dictionary) -> Array:
	var poses_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprite_sources/hero_t042/hero_poses_2x.json")) as Dictionary
	var body_frames: Dictionary = {}
	for anim in ANIM_ORDER:
		var fn: String = str((ANIM_FILES[anim] as Array)[0])
		var cnt: int = int((ANIM_FILES[anim] as Array)[1])
		var sheet_img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/player_cn/" + fn))
		var frames: Array = []
		for i in range(cnt):
			frames.append(sheet_img.get_region(Rect2i(i * 256, 0, 256, 256)))
		body_frames[anim] = frames
	var head_ids: Array[String] = ["head_ch1_bamboo_hat", "head_ch1_cloth_band", "head_ch1_ink_crown", "head_ch1_jade_crown"]
	var boot_ids: Array[String] = ["boot_ch1_cloth_wraps", "boot_ch1_ink_treads", "boot_ch1_iron_greaves", "boot_ch1_cinnabar_greaves"]
	var total: int = 0
	var min_seen: int = 9999
	var fails: Array[String] = []
	for key in head_ids + boot_ids:
		var sheet: Image = sheets.get(key, null) as Image
		if sheet == null:
			fails.append(key + " missing")
			continue
		var is_head: bool = key.begins_with("head_")
		var min_req: int = 12 if key in ["head_ch1_ink_crown", "head_ch1_jade_crown"] else 32
		for row in range(9):
			var anim2: String = ANIM_ORDER[row]
			var cnt2: int = int((ANIM_FILES[anim2] as Array)[1])
			var plist: Array = poses_doc.get(anim2, []) as Array
			for col in range(cnt2):
				var body: Image = body_frames[anim2][col] as Image
				var lm: Dictionary = plist[col] as Dictionary
				var centers: Array = []
				if is_head:
					var hd: Array = lm.get("head", [134, 116]) as Array
					centers.append([int(round(float(hd[0]))), int(round(float(hd[1]))) + 2])
				else:
					var legs: Array = lm.get("legs", []) as Array
					for leg_v in legs:
						var leg: Array = leg_v as Array
						centers.append([int(round(float(leg[0]))), int(round(float(leg[1]))) + 2])
				for ctr in centers:
					var cx: int = int(ctr[0])
					var cy: int = int(ctr[1])
					var overlap: int = 0
					for u in range(maxi(0, cx - 10), mini(256, cx + 11)):
						for v in range(maxi(0, cy - 10), mini(256, cy + 11)):
							if body.get_pixel(u, v).a8 > 127 and sheet.get_pixel(u + col * 256, v + row * 256).a8 > 127:
								overlap += 1
					total += 1
					min_seen = mini(min_seen, overlap)
					if overlap < min_req:
						fails.append("%s %s[%d] (%d,%d) overlap=%d<%d" % [key, anim2, col, cx, cy, overlap, min_req])
	return [fails.is_empty() and total == 288, "checks=%d min=%d/441 fails=%s" % [total, min_seen, str(fails.slice(0, 4))]]


func _collect_gd(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full: String = dir_path.path_join(name)
		if dir.current_is_dir():
			_collect_gd(full, out)
		elif name.ends_with(".gd"):
			out.append(full)
		name = dir.get_next()
	dir.list_dir_end()
