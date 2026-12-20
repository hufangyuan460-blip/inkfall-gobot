extends RefCounted
class_name IconLibrary
## 《墨劫》统一图标/贴图索引（全部来自云盘新素材切图，禁止色块占位）：
## - 4 枚主动墨技图标：墨波 / 飞白掠 / 镇岳印 / 引魂障；
## - 4 级宝箱与 4 把钥匙图标；
## - 序章 4 件真实透明道具：石中残剑 / 青釉裂陶罐 / 碎炭火盆 / 破木栅栏。

const PROP_DIR: String = "res://assets/sprites/props/prologue/"
const ICON_DIR: String = "res://assets/sprites/ui/icons/"

const SKILL_ICON_FILES: Dictionary = {
	"skill_ink_wave": "skill_ink_wave.png",
	"skill_feibai_dash": "skill_feibai_dash.png",
	"skill_zhenyue_seal": "skill_zhenyue_seal.png",
	"skill_soul_ward": "skill_soul_ward.png",
}
const CHEST_ICON_FILES: Dictionary = {
	"chest_wood": "chest_wood.png",
	"chest_cyan": "chest_cyan.png",
	"chest_amber": "chest_amber.png",
	"chest_vermilion": "chest_vermilion.png",
}
const KEY_ICON_FILES: Dictionary = {
	"key_iron": "key_iron.png",
	"key_bronze": "key_bronze.png",
	"key_gold": "key_gold.png",
	"key_seal": "key_seal.png",
}
const BRANCH_FALLBACK_SKILL: Dictionary = {
	"xuanmo": "skill_zhenyue_seal",
	"feibai": "skill_feibai_dash",
	"cangqing": "skill_ink_wave",
	"hupo": "skill_soul_ward",
	"zhusha": "skill_zhenyue_seal",
}
const PROP_FILES: Dictionary = {
	"stone_sword": "stone_sword.png",
	"celadon_jar": "celadon_jar.png",
	"charcoal_brazier": "charcoal_brazier.png",
	"broken_fence": "broken_fence.png",
}

static var _cache: Dictionary = {}


static func _load_tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache.get(path) as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_cache[path] = tex
	return tex


static func get_skill_icon(skill_id: String) -> Texture2D:
	if SKILL_ICON_FILES.has(skill_id):
		return _load_tex(ICON_DIR + str(SKILL_ICON_FILES[skill_id]))
	return null


static func get_branch_skill_icon(branch_id: String) -> Texture2D:
	var sid: String = str(BRANCH_FALLBACK_SKILL.get(branch_id, ""))
	return get_skill_icon(sid)


static func get_skill_icon_for_node(node: Dictionary) -> Texture2D:
	var eff: Dictionary = node.get("effects", {}) as Dictionary
	var sid: String = str(eff.get("unlock_skill", ""))
	var direct: Texture2D = get_skill_icon(sid)
	if direct != null:
		return direct
	if str(node.get("type", "")) == "skill" or not sid.is_empty():
		return get_branch_skill_icon(str(node.get("branch", "")))
	return null


static func get_chest_icon(chest_id: String) -> Texture2D:
	if CHEST_ICON_FILES.has(chest_id):
		return _load_tex(ICON_DIR + str(CHEST_ICON_FILES[chest_id]))
	return null


static func get_key_icon(key_id: String) -> Texture2D:
	if KEY_ICON_FILES.has(key_id):
		return _load_tex(ICON_DIR + str(KEY_ICON_FILES[key_id]))
	return null


static func get_item_icon(item_id: String) -> Texture2D:
	var chest: Texture2D = get_chest_icon(item_id)
	if chest != null:
		return chest
	return get_key_icon(item_id)


static func get_prop_texture(prop_name: String) -> Texture2D:
	if PROP_FILES.has(prop_name):
		return _load_tex(PROP_DIR + str(PROP_FILES[prop_name]))
	return null


static func get_prop_path(prop_name: String) -> String:
	if PROP_FILES.has(prop_name):
		return PROP_DIR + str(PROP_FILES[prop_name])
	return ""


static func clear_cache() -> void:
	_cache.clear()
