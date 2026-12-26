extends RefCounted
class_name PaperDollRig
## 《墨劫》V9.7 2D 像素纸娃娃分层驱动器（对标《神之天平》Paper-Doll Layering）。
## - BaseBodyLayer 为主帧表驱动器；BackEquipLayer / BootsLayer / ArmorLayer / HeadAccLayer / CapeLayer
##   共用与主角完全一致的单帧画布（128×128）、8 套动画、20 帧顺序、offset/脚底基准线；
## - 每帧由本 rig 统一 copy base 的 animation / frame / transform / flip，禁止各层自行播放导致错帧；
## - 穿/脱装备只替换对应层 Texture（重建该层同网格 SpriteFrames），不重载场景、不移动角色；
## - 所有层强制 TEXTURE_FILTER_NEAREST，硬边像素零平滑。

const CELL: int = 256
const COLS: int = 6
const ROWS: int = 9
const ANIM_ORDER: Array[String] = ["idle", "run", "jump", "fall", "attack1", "attack2", "hurt", "death", "parry"]
const ANIM_FRAME_COUNTS: Dictionary = {
	"idle": 4, "run": 6, "jump": 1, "fall": 1, "attack1": 4, "attack2": 4, "hurt": 1, "death": 2, "parry": 1,
}
const LAYER_FOR_SLOT: Dictionary = {
	"armor": "armor",
	"boots": "boots",
	"head": "head",
	"cloak": "cloak",
}
const SLOT_FOR_LAYER: Dictionary = {
	"armor": "armor",
	"boots": "boots",
	"head": "head",
	"cloak": "cloak",
}
const FOOT_BASELINE_CELL_Y: int = 222

## V9.8：同网格纸娃娃层 SpriteFrames 按贴图路径全局缓存（跨进房/跨换装复用，避免反复重建 14 组 AtlasTexture）
static var _frames_cache: Dictionary = {}


static func clear_frames_cache() -> void:
	_frames_cache.clear()


var base_sprite: AnimatedSprite2D = null
var layer_nodes: Dictionary = {}  # layer_key -> AnimatedSprite2D (armor/boots/head/cloak)
var _skin: Dictionary = {}
var _layer_sheets: Dictionary = {}
var _layer_item_ids: Dictionary = {}
var sync_count: int = 0
var layer_switch_count: int = 0
var last_switched_layer: String = ""


func setup(p_base: AnimatedSprite2D, p_layers: Dictionary, p_skin: Dictionary) -> void:
	base_sprite = p_base
	layer_nodes = p_layers
	_skin = p_skin.duplicate(true)
	_layer_sheets.clear()
	_layer_item_ids.clear()
	for key in layer_nodes.keys():
		var node: AnimatedSprite2D = layer_nodes[key] as AnimatedSprite2D
		if node == null:
			continue
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		node.centered = true
		node.speed_scale = 0.0
		node.z_as_relative = true
		node.visible = false
		_copy_base_pose(node)
	sync_to_base()


func _copy_base_pose(node: AnimatedSprite2D) -> void:
	if node == null or base_sprite == null:
		return
	node.position = base_sprite.position
	node.rotation = base_sprite.rotation
	node.scale = base_sprite.scale
	node.flip_h = base_sprite.flip_h
	node.flip_v = base_sprite.flip_v
	node.offset = base_sprite.offset


func _anim_spec(anim_name: String) -> Dictionary:
	var anims: Dictionary = _skin.get("animations", {}) as Dictionary
	var spec: Dictionary = anims.get(anim_name, {}) as Dictionary
	return spec


func _build_packed_frames(sheet_path: String) -> SpriteFrames:
	if _frames_cache.has(sheet_path):
		var cached_sf: SpriteFrames = _frames_cache[sheet_path] as SpriteFrames
		if cached_sf != null:
			return cached_sf
	var sf: SpriteFrames = SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	var tex: Texture2D = load(sheet_path) as Texture2D if ResourceLoader.exists(sheet_path) else null
	for row in range(ANIM_ORDER.size()):
		var anim_name: String = ANIM_ORDER[row]
		var count: int = int(ANIM_FRAME_COUNTS.get(anim_name, 1))
		var spec: Dictionary = _anim_spec(anim_name)
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, float(spec.get("fps", 10.0)))
		sf.set_animation_loop(anim_name, bool(spec.get("loop", false)))
		for col in range(count):
			if tex != null:
				var atlas: AtlasTexture = AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(col * CELL, row * CELL, CELL, CELL)
				sf.add_frame(anim_name, atlas)
			else:
				var empty_img: Image = Image.create(CELL, CELL, false, Image.FORMAT_RGBA8)
				empty_img.fill(Color(0, 0, 0, 0))
				var empty_tex: ImageTexture = ImageTexture.create_from_image(empty_img)
				sf.add_frame(anim_name, empty_tex)
	_frames_cache[sheet_path] = sf
	return sf


func set_layer_for_slot(slot_key: String, item_id: String, sheet_path: String) -> bool:
	var layer_key: String = str(LAYER_FOR_SLOT.get(slot_key, ""))
	if layer_key.is_empty():
		return false
	var node: AnimatedSprite2D = layer_nodes.get(layer_key, null) as AnimatedSprite2D
	if node == null:
		return false
	var prev_anim: String = str(base_sprite.animation) if base_sprite != null else "idle"
	var prev_frame: int = base_sprite.frame if base_sprite != null else 0
	var prev_progress: float = base_sprite.frame_progress if base_sprite != null else 0.0
	var effective_path: String = sheet_path
	if not effective_path.is_empty() and not ResourceLoader.exists(effective_path) and not FileAccess.file_exists(effective_path):
		effective_path = ""
	if effective_path.is_empty():
		node.visible = false
		node.sprite_frames = null
		_layer_sheets[layer_key] = ""
		_layer_item_ids[layer_key] = ""
		last_switched_layer = layer_key
		layer_switch_count += 1
		sync_to_base()
		return true
	var same_sheet: bool = str(_layer_sheets.get(layer_key, "")) == effective_path and node.sprite_frames != null
	if not same_sheet:
		node.sprite_frames = _build_packed_frames(effective_path)
		_layer_sheets[layer_key] = effective_path
	_layer_item_ids[layer_key] = item_id
	node.visible = true
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.centered = true
	node.speed_scale = 0.0
	if node.sprite_frames != null and node.sprite_frames.has_animation(prev_anim):
		node.animation = prev_anim
		node.frame = clampi(prev_frame, 0, maxi(0, node.sprite_frames.get_frame_count(prev_anim) - 1))
		node.frame_progress = prev_progress
	_copy_base_pose(node)
	last_switched_layer = layer_key
	layer_switch_count += 1
	sync_to_base()
	return true


func clear_layer(layer_key: String) -> void:
	var node: AnimatedSprite2D = layer_nodes.get(layer_key, null) as AnimatedSprite2D
	if node == null:
		return
	node.visible = false
	node.sprite_frames = null
	_layer_sheets[layer_key] = ""
	_layer_item_ids[layer_key] = ""
	layer_switch_count += 1
	last_switched_layer = layer_key


func sync_to_base() -> void:
	if base_sprite == null:
		return
	var anim_name: String = str(base_sprite.animation)
	var frame_idx: int = base_sprite.frame
	var progress: float = base_sprite.frame_progress
	for key in layer_nodes.keys():
		var node: AnimatedSprite2D = layer_nodes[key] as AnimatedSprite2D
		if node == null or not node.visible or node.sprite_frames == null:
			continue
		if not node.sprite_frames.has_animation(anim_name):
			continue
		node.speed_scale = 0.0
		if node.animation != anim_name:
			node.animation = anim_name
		var max_f: int = maxi(0, node.sprite_frames.get_frame_count(anim_name) - 1)
		node.frame = clampi(frame_idx, 0, max_f)
		node.frame_progress = progress
		node.flip_h = base_sprite.flip_h
		node.flip_v = base_sprite.flip_v
		node.offset = base_sprite.offset
		node.position = base_sprite.position
		node.rotation = base_sprite.rotation
		node.scale = base_sprite.scale
	sync_count += 1


func get_layer_sheet(layer_key: String) -> String:
	return str(_layer_sheets.get(layer_key, ""))


func get_layer_item_id(layer_key: String) -> String:
	return str(_layer_item_ids.get(layer_key, ""))


func get_layer_node(layer_key: String) -> AnimatedSprite2D:
	return layer_nodes.get(layer_key, null) as AnimatedSprite2D


func get_foot_baseline_local_y() -> float:
	if base_sprite == null:
		return -1.0
	if base_sprite.sprite_frames == null or not base_sprite.sprite_frames.has_animation(base_sprite.animation):
		return -1.0
	var tex: Texture2D = base_sprite.sprite_frames.get_frame_texture(base_sprite.animation, 0)
	if tex == null:
		return -1.0
	return (float(FOOT_BASELINE_CELL_Y) - float(tex.get_height()) * 0.5 + base_sprite.offset.y) * absf(base_sprite.scale.y)


func get_sync_state() -> Dictionary:
	if base_sprite == null:
		return {}
	var out: Dictionary = {
		"animation": str(base_sprite.animation),
		"frame": base_sprite.frame,
		"frame_progress": base_sprite.frame_progress,
		"offset": base_sprite.offset,
		"position": base_sprite.position,
		"rotation": base_sprite.rotation,
		"scale": base_sprite.scale,
		"flip_h": base_sprite.flip_h,
		"foot_baseline_y": get_foot_baseline_local_y(),
		"sync_count": sync_count,
		"layer_switch_count": layer_switch_count,
		"last_switched_layer": last_switched_layer,
		"layers": {},
	}
	var layers_out: Dictionary = {}
	for key in layer_nodes.keys():
		var node: AnimatedSprite2D = layer_nodes[key] as AnimatedSprite2D
		if node == null:
			continue
		layers_out[key] = {
			"visible": node.visible,
			"texture_filter": int(node.texture_filter),
			"animation": str(node.animation),
			"frame": node.frame,
			"offset": node.offset,
			"position": node.position,
			"rotation": node.rotation,
			"scale": node.scale,
			"flip_h": node.flip_h,
			"sheet": str(_layer_sheets.get(key, "")),
			"item_id": str(_layer_item_ids.get(key, "")),
			"canvas_size": (node.sprite_frames.get_frame_texture(node.animation, 0).get_size() if node.sprite_frames != null and node.sprite_frames.has_animation(node.animation) and node.sprite_frames.get_frame_count(node.animation) > 0 else Vector2.ZERO),
			"z_index": node.z_index,
		}
	out["layers"] = layers_out
	return out
