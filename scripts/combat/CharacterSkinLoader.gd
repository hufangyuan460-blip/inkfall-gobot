extends RefCounted
class_name CharacterSkinLoader
## 《墨劫》无痛换皮管线：从 data/skins.json 加载任意动作切片与水墨适配着色器，
## 彻底解耦角色视觉资源与碰撞/战斗逻辑（后续 PixelLab 转绘主角零代码改动即可替换）。

const INK_CHAR_SHADER_PATH: String = "res://shaders/ink_character.gdshader"

## V9.8：同一 skin 的 SpriteFrames（8 动画 × 多 AtlasTexture）只构建一次并在多次进房/重生间复用
static var _frames_cache: Dictionary = {}


static func clear_cache() -> void:
	_frames_cache.clear()


static func _get_skin_def(skin_id: String) -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return {}
	var dl: Node = tree.root.get_node_or_null("DataLoader")
	if dl == null:
		return {}
	return dl.call("get_skin", skin_id) as Dictionary


static func apply_skin(sprite: AnimatedSprite2D, skin_id: String) -> ShaderMaterial:
	var skin: Dictionary = _get_skin_def(skin_id)
	if skin.is_empty():
		push_warning("CharacterSkinLoader: skin '%s' not found in data/skins.json" % skin_id)
		return null

	var sf: SpriteFrames = null
	if _frames_cache.has(skin_id):
		sf = _frames_cache[skin_id] as SpriteFrames
	if sf == null:
		sf = SpriteFrames.new()
		if sf.has_animation("default"):
			sf.remove_animation("default")

		var default_fw: int = int(skin.get("frame_width", 200))
		var default_fh: int = int(skin.get("frame_height", 200))
		var anims: Dictionary = skin.get("animations", {}) as Dictionary

		for anim_name in anims.keys():
			var spec: Dictionary = anims[anim_name] as Dictionary
			var tex_path: String = str(spec.get("path", ""))
			if tex_path.is_empty() or not ResourceLoader.exists(tex_path):
				continue
			var tex: Texture2D = load(tex_path)
			if tex == null:
				continue
			sf.add_animation(str(anim_name))
			sf.set_animation_speed(str(anim_name), float(spec.get("fps", 10.0)))
			sf.set_animation_loop(str(anim_name), bool(spec.get("loop", false)))
			var count: int = maxi(1, int(spec.get("frames", 1)))
			var fw: int = int(spec.get("frame_width", int(tex.get_width() / count)))
			var fh: int = int(spec.get("frame_height", tex.get_height()))
			if fw <= 0:
				fw = default_fw
			if fh <= 0:
				fh = default_fh
			for i in range(count):
				var atlas: AtlasTexture = AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(i * fw, 0, fw, fh)
				sf.add_frame(str(anim_name), atlas)
		_frames_cache[skin_id] = sf

	sprite.sprite_frames = sf
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.offset = Vector2(0.0, float(skin.get("foot_offset_y", -22.0)))
	var sk_scale: float = float(skin.get("sprite_scale", 1.0))
	sprite.scale = Vector2(sk_scale, sk_scale)

	var mat: ShaderMaterial = null
	if ResourceLoader.exists(INK_CHAR_SHADER_PATH):
		mat = ShaderMaterial.new()
		mat.shader = load(INK_CHAR_SHADER_PATH)
		var sh: Dictionary = skin.get("shader", {}) as Dictionary
		mat.set_shader_parameter("demon_mode", float(sh.get("demon_mode", 0.0)))
		mat.set_shader_parameter("desaturate", float(sh.get("desaturate", 0.34)))
		mat.set_shader_parameter("ink_grade_strength", float(sh.get("ink_grade_strength", 0.56)))
		mat.set_shader_parameter("preserve_cinnabar", float(sh.get("preserve_cinnabar", 0.62)))
		mat.set_shader_parameter("outline_strength", float(sh.get("outline_strength", 0.78)))
		mat.set_shader_parameter("tint_shadow", _arr_to_color(sh.get("tint_shadow", [0.11, 0.16, 0.19])))
		mat.set_shader_parameter("tint_highlight", _arr_to_color(sh.get("tint_highlight", [0.76, 0.80, 0.78])))
		mat.set_shader_parameter("outline_color", _arr_to_color(sh.get("outline_color", [0.04, 0.055, 0.07])))
		mat.set_shader_parameter("flash_amount", 0.0)
		sprite.material = mat
	return mat


static func _arr_to_color(arr: Variant) -> Color:
	if arr is Array and (arr as Array).size() >= 3:
		var a: Array = arr as Array
		return Color(float(a[0]), float(a[1]), float(a[2]), 1.0)
	return Color(0.12, 0.16, 0.19, 1.0)
