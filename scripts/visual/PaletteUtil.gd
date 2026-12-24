extends RefCounted
class_name PaletteUtil
## 《墨劫》V9.7 品质色板统一入口：把 items.json 的 palette_id 映射为 palette_swap.gdshader 参数。
## 同款不同品质（凡品/良品/稀有/极品/绝世朱砂）共享同一像素贴图与动作模板，仅色板/微光变化。

const SHADER_PATH: String = "res://shaders/palette_swap.gdshader"
const PALETTES: Dictionary = {
	"common": {"id": 0, "tint": Color(1.0, 1.0, 1.0, 1.0), "accent": Color(0.72, 0.78, 0.82, 1.0), "strength": 0.0, "glow": 0.0},
	"fine": {"id": 1, "tint": Color(0.91, 0.98, 1.0, 1.0), "accent": Color(0.62, 0.82, 0.88, 1.0), "strength": 0.18, "glow": 0.05},
	"spirit": {"id": 1, "tint": Color(0.91, 0.98, 1.0, 1.0), "accent": Color(0.62, 0.82, 0.88, 1.0), "strength": 0.18, "glow": 0.05},
	"rare": {"id": 2, "tint": Color(0.82, 0.94, 1.0, 1.0), "accent": Color(0.45, 0.78, 0.95, 1.0), "strength": 0.26, "glow": 0.12},
	"mystic": {"id": 3, "tint": Color(1.0, 0.92, 0.78, 1.0), "accent": Color(0.95, 0.68, 0.30, 1.0), "strength": 0.30, "glow": 0.20},
	"unique": {"id": 4, "tint": Color(1.0, 0.86, 0.80, 1.0), "accent": Color(0.95, 0.32, 0.22, 1.0), "strength": 0.34, "glow": 0.28},
}
const RARITY_TO_PALETTE: Dictionary = {
	"common": "common", "spirit": "fine", "fine": "fine", "rare": "rare", "mystic": "mystic", "unique": "unique",
}


static func normalize_palette_id(raw: String) -> String:
	var key: String = raw.strip_edges().to_lower()
	if PALETTES.has(key):
		return key
	if RARITY_TO_PALETTE.has(key):
		return str(RARITY_TO_PALETTE[key])
	return "common"


static func get_palette_spec(palette_id: String) -> Dictionary:
	var key: String = normalize_palette_id(palette_id)
	return (PALETTES[key] as Dictionary).duplicate(true)


static func get_palette_int(palette_id: String) -> int:
	return int(get_palette_spec(palette_id).get("id", 0))


static func make_material(palette_id: String) -> ShaderMaterial:
	var spec: Dictionary = get_palette_spec(palette_id)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if ResourceLoader.exists(SHADER_PATH):
		mat.shader = load(SHADER_PATH) as Shader
	mat.resource_name = "PaletteSwap_%s" % normalize_palette_id(palette_id)
	apply_to_material(mat, palette_id)
	return mat


static func apply_to_material(mat: ShaderMaterial, palette_id: String) -> void:
	if mat == null:
		return
	var spec: Dictionary = get_palette_spec(palette_id)
	mat.set_shader_parameter("palette_id", int(spec.get("id", 0)))
	mat.set_shader_parameter("tint_color", spec.get("tint", Color.WHITE))
	mat.set_shader_parameter("accent_color", spec.get("accent", Color(0.72, 0.78, 0.82, 1.0)))
	mat.set_shader_parameter("palette_strength", float(spec.get("strength", 0.0)))
	mat.set_shader_parameter("glow_strength", float(spec.get("glow", 0.0)))


static func apply_to_canvas_item(item: CanvasItem, palette_id: String) -> ShaderMaterial:
	if item == null:
		return null
	var mat: ShaderMaterial = item.material as ShaderMaterial
	if mat == null or mat.shader == null or mat.shader.resource_path != SHADER_PATH:
		mat = make_material(palette_id)
		item.material = mat
	else:
		apply_to_material(mat, palette_id)
	item.set_meta("palette_id", normalize_palette_id(palette_id))
	return mat
