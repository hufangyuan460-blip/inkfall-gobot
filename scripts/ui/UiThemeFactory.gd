extends RefCounted
class_name UiThemeFactory
## 《墨劫》V8.1 统一暗墨古铜 UI 主题工厂：
## - 所有主要面板 / 按钮 / 槽位卡 / 分隔线集中由本工厂产出同一套视觉语言：
##   暗墨半透底 + 古铜细线 + 云纹角花 + 菱形分割 + 选中琥珀微光边；
## - 热替换路径：tools/import_v81_ui_assets.py 从云端硬盘切图后写出
##   res://assets/sprites/ui/v8_1/kit_manifest.json + 九宫格 PNG；本工厂自动优先加载，
##   素材缺失时使用同规格程序化九宫格纹理兜底（绝不使用 Godot 默认灰框/纯色占位块）。

const SKIN_ID: String = "dark_ink_bronze"
const KIT_DIR: String = "res://assets/sprites/ui/v8_1/"
const MANIFEST_PATH: String = "res://assets/sprites/ui/v8_1/kit_manifest.json"
const LAMP_V2_PATH: String = "res://assets/sprites/props/shrine-lamp-v2.png"
const LAMP_FALLBACK_PATH: String = "res://assets/sprites/props/shrine-lamp-fallback-lit.png"

const INK_DEEP: Color = Color(0.035, 0.045, 0.056, 0.97)
const INK_BASE: Color = Color(0.055, 0.070, 0.086, 0.93)
const INK_CARD: Color = Color(0.078, 0.098, 0.118, 0.94)
const INK_INSET: Color = Color(0.043, 0.055, 0.068, 0.94)
const BRONZE_DIM: Color = Color(0.40, 0.31, 0.20, 0.90)
const BRONZE: Color = Color(0.72, 0.56, 0.34, 0.96)
const BRONZE_BRIGHT: Color = Color(0.90, 0.73, 0.44, 0.98)
const AMBER: Color = Color(0.99, 0.80, 0.45, 1.0)
const PAPER: Color = Color(0.93, 0.90, 0.83, 1.0)
const DISABLED_INK: Color = Color(0.045, 0.052, 0.060, 0.80)
## V8.3 五阶稀有度精确色值
const RARITY_COLORS: Dictionary = {
	"common": Color(0.541176, 0.560784, 0.588235, 1.0), # #8a8f96
	"spirit": Color(0.219608, 0.788235, 0.478431, 1.0), # #38c97a
	"rare": Color(0.290196, 0.619608, 1.0, 1.0),        # #4a9eff
	"mystic": Color(0.949020, 0.713725, 0.239216, 1.0), # #f2b63d
	"unique": Color(0.937255, 0.294118, 0.247059, 1.0), # #ef4b3f
}
const RARITY_LABELS: Dictionary = {
	"common": "凡品",
	"spirit": "良品",
	"rare": "稀有",
	"mystic": "极品",
	"unique": "绝世",
}
const RARITY_ORDER: Array[String] = ["common", "spirit", "rare", "mystic", "unique"]
const FOCUS_AMBER: Color = Color(1.0, 0.78, 0.34, 1.0)
const RARITY_BORDER_PX: int = 2
const FOCUS_BORDER_PX: int = 3

static var _texture_cache: Dictionary = {}
static var _style_cache: Dictionary = {}
static var _manifest: Dictionary = {}
static var _manifest_loaded: bool = false


static func get_skin_id() -> String:
	return SKIN_ID


static func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	_manifest = {}
	if FileAccess.file_exists(MANIFEST_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_manifest = parsed as Dictionary


static func is_kit_imported() -> bool:
	_ensure_manifest()
	if _manifest.is_empty():
		return false
	for key in _manifest.keys():
		var item: Variant = _manifest[key]
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var rel: String = str((item as Dictionary).get("file", ""))
		if not rel.is_empty() and not ResourceLoader.exists(KIT_DIR + rel):
			return false
	return true


static func reload_manifest() -> void:
	_manifest_loaded = false
	_manifest = {}
	_style_cache.clear()
	_ensure_manifest()


static func get_lamp_texture() -> Texture2D:
	if ResourceLoader.exists(LAMP_V2_PATH):
		var t2: Texture2D = load(LAMP_V2_PATH) as Texture2D
		if t2 != null:
			return t2
	if ResourceLoader.exists(LAMP_FALLBACK_PATH):
		var tf: Texture2D = load(LAMP_FALLBACK_PATH) as Texture2D
		if tf != null:
			return tf
	return null


static func get_lamp_texture_path() -> String:
	if ResourceLoader.exists(LAMP_V2_PATH):
		return LAMP_V2_PATH
	if ResourceLoader.exists(LAMP_FALLBACK_PATH):
		return LAMP_FALLBACK_PATH
	return ""


static func _manifest_item(key: String) -> Dictionary:
	_ensure_manifest()
	if _manifest.has(key) and typeof(_manifest[key]) == TYPE_DICTIONARY:
		return _manifest[key] as Dictionary
	return {}


static func _kit_texture(key: String) -> Texture2D:
	var item: Dictionary = _manifest_item(key)
	if item.is_empty():
		return null
	var rel: String = str(item.get("file", ""))
	if rel.is_empty():
		return null
	var full: String = KIT_DIR + rel
	if not ResourceLoader.exists(full):
		return null
	return load(full) as Texture2D


static func _put_px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func _draw_corner_motif(img: Image, x0: int, y0: int, dx: int, dy: int, w: int, h: int) -> void:
	# 古铜云纹角花（稀疏回卷云纹，四角镜像；不压正文、不呈色块）
	var pts: Array = [
		[0, 0], [1, 0], [2, 0], [3, 0],
		[0, 1], [0, 2], [0, 3],
		[2, 1], [3, 1], [4, 1],
		[2, 2], [4, 2],
		[2, 3], [3, 3], [4, 3], [5, 3],
		[3, 4], [5, 4],
		[4, 5], [5, 5], [6, 5], [6, 6],
	]
	for p in pts:
		var px: int = x0 + (int(p[0]) if dx > 0 else -int(p[0]))
		var py: int = y0 + (int(p[1]) if dy > 0 else -int(p[1]))
		if px >= 0 and py >= 0 and px < w and py < h:
			var bright: bool = (int(p[0]) == 2 and int(p[1]) == 2)
			img.set_pixel(px, py, BRONZE_BRIGHT if bright else BRONZE)


static func _make_panel_texture() -> ImageTexture:
	var w: int = 32
	var h: int = 32
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(INK_BASE)
	# 内侧 1px 墨影，外缘 1px 暗墨 + 1px 古铜细线
	for x in range(w):
		for y in range(h):
			var edge: int = mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			if edge == 0:
				img.set_pixel(x, y, INK_DEEP)
			elif edge == 1:
				img.set_pixel(x, y, BRONZE)
			elif edge == 2:
				img.set_pixel(x, y, Color(BRONZE_DIM.r, BRONZE_DIM.g, BRONZE_DIM.b, 0.42))
	# 轻微暗墨云纹纹理（仅在角区与边缘，中央拉伸区保持平稳）
	for x in range(3, w - 3, 5):
		img.set_pixel(x, 3, Color(0.16, 0.20, 0.23, 0.55))
		img.set_pixel(x + 2, h - 4, Color(0.16, 0.20, 0.23, 0.55))
	_draw_corner_motif(img, 3, 3, 1, 1, w, h)
	_draw_corner_motif(img, w - 4, 3, -1, 1, w, h)
	_draw_corner_motif(img, 3, h - 4, 1, -1, w, h)
	_draw_corner_motif(img, w - 4, h - 4, -1, -1, w, h)
	return ImageTexture.create_from_image(img)


static func _make_button_texture(state: String) -> ImageTexture:
	var w: int = 32
	var h: int = 18
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var fill: Color = INK_CARD
	var border: Color = BRONZE
	var inner: Color = Color(0.34, 0.27, 0.18, 0.75)
	var accent: Color = BRONZE_BRIGHT
	match state:
		"hover", "focus":
			fill = Color(0.115, 0.132, 0.145, 0.97)
			border = AMBER
			inner = Color(0.74, 0.55, 0.30, 0.88)
			accent = Color(1.0, 0.92, 0.68, 1.0)
		"pressed":
			fill = Color(0.080, 0.070, 0.056, 0.98)
			border = BRONZE_BRIGHT
			inner = Color(0.52, 0.36, 0.20, 0.86)
			accent = AMBER
		"disabled":
			fill = DISABLED_INK
			border = Color(0.30, 0.29, 0.26, 0.62)
			inner = Color(0.20, 0.19, 0.17, 0.50)
			accent = Color(0.36, 0.34, 0.30, 0.65)
	img.fill(fill)
	for x in range(w):
		for y in range(h):
			var edge: int = mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			if edge == 0:
				img.set_pixel(x, y, INK_DEEP)
			elif edge == 1:
				img.set_pixel(x, y, border)
			elif edge == 2 and (y <= 2 or y >= h - 3):
				img.set_pixel(x, y, inner)
	# 古铜小菱角与选中琥珀微光边
	for p in [[3, 3], [w - 4, 3], [3, h - 4], [w - 4, h - 4]]:
		img.set_pixel(int(p[0]), int(p[1]), accent)
	if state == "hover" or state == "focus":
		for x in range(4, w - 4):
			img.set_pixel(x, 2, Color(AMBER.r, AMBER.g, AMBER.b, 0.42))
			img.set_pixel(x, h - 3, Color(AMBER.r, AMBER.g, AMBER.b, 0.30))
		for y in range(4, h - 4):
			img.set_pixel(2, y, Color(AMBER.r, AMBER.g, AMBER.b, 0.52))
			img.set_pixel(w - 3, y, Color(AMBER.r, AMBER.g, AMBER.b, 0.52))
	return ImageTexture.create_from_image(img)


static func _make_slot_texture() -> ImageTexture:
	var w: int = 32
	var h: int = 32
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.072, 0.092, 0.110, 0.93))
	for x in range(w):
		for y in range(h):
			var edge: int = mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			if edge == 0:
				img.set_pixel(x, y, INK_DEEP)
			elif edge == 1:
				img.set_pixel(x, y, Color(0.58, 0.46, 0.28, 0.92))
			elif edge == 2:
				img.set_pixel(x, y, Color(0.30, 0.24, 0.16, 0.55))
	_draw_corner_motif(img, 3, 3, 1, 1, w, h)
	_draw_corner_motif(img, w - 4, 3, -1, 1, w, h)
	_draw_corner_motif(img, 3, h - 4, 1, -1, w, h)
	_draw_corner_motif(img, w - 4, h - 4, -1, -1, w, h)
	return ImageTexture.create_from_image(img)


static func _make_inset_texture() -> ImageTexture:
	var w: int = 24
	var h: int = 24
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(INK_INSET)
	for x in range(w):
		for y in range(h):
			var edge: int = mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			if edge == 0:
				img.set_pixel(x, y, Color(0.22, 0.18, 0.12, 0.88))
			elif edge == 1:
				img.set_pixel(x, y, Color(0.34, 0.28, 0.18, 0.62))
			elif edge == 2:
				img.set_pixel(x, y, Color(0.12, 0.15, 0.17, 0.55))
	return ImageTexture.create_from_image(img)


static func _make_divider_texture() -> ImageTexture:
	var w: int = 48
	var h: int = 9
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x in range(w):
		if x >= 21 and x <= 26:
			continue
		img.set_pixel(x, 4, Color(0.62, 0.48, 0.28, 0.62 if (x % 6 != 0) else 0.86))
		img.set_pixel(x, 3, Color(0.34, 0.27, 0.17, 0.32))
		img.set_pixel(x, 5, Color(0.34, 0.27, 0.17, 0.32))
	var cx: int = w / 2
	for d in [[0, -3], [0, -2], [0, 2], [0, 3], [-1, -2], [1, -2], [-1, 2], [1, 2], [-2, -1], [2, -1], [-2, 1], [2, 1], [-3, 0], [3, 0], [0, -1], [0, 1], [-1, 0], [1, 0], [0, 0]]:
		img.set_pixel(cx + int(d[0]), 4 + int(d[1]), AMBER if (d[0] == 0 and d[1] == 0) else BRONZE_BRIGHT)
	return ImageTexture.create_from_image(img)


static func _proc_texture(key: String) -> Texture2D:
	if _texture_cache.has(key):
		return _texture_cache[key] as Texture2D
	var tex: Texture2D = null
	match key:
		"panel": tex = _make_panel_texture()
		"card", "slot": tex = _make_slot_texture()
		"inset": tex = _make_inset_texture()
		"divider": tex = _make_divider_texture()
		"button_normal": tex = _make_button_texture("normal")
		"button_hover": tex = _make_button_texture("hover")
		"button_focus": tex = _make_button_texture("focus")
		"button_pressed": tex = _make_button_texture("pressed")
		"button_disabled": tex = _make_button_texture("disabled")
		_: tex = _make_panel_texture()
	_texture_cache[key] = tex
	return tex


static func get_texture(key: String) -> Texture2D:
	_ensure_manifest()
	var kit: Texture2D = _kit_texture(key)
	if kit != null:
		return kit
	# manifest 里找不到时回退到同规格程序化九宫格
	return _proc_texture(key)


static func _texture_style(tex_key: String, variant: String, content: Vector4) -> StyleBoxTexture:
	var cache_key: String = "tex:%s:%s" % [tex_key, variant]
	if _style_cache.has(cache_key):
		return _style_cache[cache_key] as StyleBoxTexture
	var tex: Texture2D = get_texture(tex_key)
	var item: Dictionary = _manifest_item(tex_key)
	var margin_l: float = float(item.get("margin_left", 10.0 if tex_key in ["panel", "card", "slot"] else 6.0))
	var margin_t: float = float(item.get("margin_top", 10.0 if tex_key in ["panel", "card", "slot"] else 5.0))
	var margin_r: float = float(item.get("margin_right", margin_l))
	var margin_b: float = float(item.get("margin_bottom", margin_t))
	var sb: StyleBoxTexture = StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = margin_l
	sb.texture_margin_top = margin_t
	sb.texture_margin_right = margin_r
	sb.texture_margin_bottom = margin_b
	sb.content_margin_left = content.x
	sb.content_margin_top = content.y
	sb.content_margin_right = content.z
	sb.content_margin_bottom = content.w
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	_style_cache[cache_key] = sb
	return sb


static func panel_style(variant: String = "panel") -> StyleBox:
	match variant:
		"inset", "hud":
			return _texture_style("inset" if is_kit_imported() == false or _kit_texture("inset") != null else "inset", "inset", Vector4(6, 4, 6, 4))
		"card", "slot":
			return _texture_style("slot", "slot", Vector4(9, 7, 9, 7))
		"hint":
			return _texture_style("inset", "hint", Vector4(5, 2, 5, 2))
		"confirm":
			return _texture_style("panel", "confirm", Vector4(10, 8, 10, 8))
		_:
			return _texture_style("panel", "panel", Vector4(10, 8, 10, 8))


static func button_style(state: String, variant: String = "normal") -> StyleBox:
	var key: String = "button_normal"
	match state:
		"hover":
			key = "button_hover"
		"focus":
			key = "button_focus"
		"pressed":
			key = "button_pressed"
		"disabled":
			key = "button_disabled"
	var pad_h: float = 10.0 if variant == "title" else (4.0 if variant == "tab" else 8.0)
	var pad_v: float = 4.0 if variant == "title" else (2.0 if variant == "tab" else 3.0)
	return _texture_style(key, variant + ":" + state, Vector4(pad_h, pad_v, pad_h, pad_v))


static func apply_panel(panel: Control, variant: String = "panel") -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", panel_style(variant))
	panel.set_meta("ink_ui_skin", SKIN_ID)
	panel.set_meta("ink_ui_variant", variant)


static func _focus_wash(btn: Button) -> void:
	if btn.disabled or not (btn.has_focus() or btn.is_hovered()):
		return
	var w := btn.size.x
	var h := btn.size.y
	if w < 8 or h < 7:
		return
	btn.draw_rect(Rect2(2,2,w-4,h-4),Color(1.0,0.70,0.31,0.09))
	for x in [2.0,w-3.0]:
		btn.draw_rect(Rect2(x,roundf(h/2)-2,1,5),Color(1.0,0.84,0.51,0.92))
	btn.draw_line(Vector2(4,h-2),Vector2(w-4,h-2),Color(0.98,0.73,0.38,0.52))

# A 120 x 6 spear would collapse to a subpixel strip in the grid.
static func fit_item_icon(icon: TextureRect, box: Rect2) -> void:
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = box.position
	icon.size = box.size
	if icon.texture != null and icon.texture.get_width() > 8 * icon.texture.get_height():
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.size.y = 4
		icon.position.y = roundf(box.get_center().y - 2)


static func display_name(value: Variant, fallback: String) -> String:
	if value is Dictionary:
		var data := value as Dictionary
		value = data.get("name",data.get("display_name",data.get("title",fallback)))
	if not (value is String or value is StringName):
		return fallback
	var label := str(value).strip_edges()
	if label.is_empty() or label.begins_with("{") or label.contains("_"):
		return fallback
	return label

static func apply_button(btn: Button, variant: String = "normal") -> void:
	if btn == null:
		return
	var wash := _focus_wash.bind(btn)
	if not btn.draw.is_connected(wash):
		btn.draw.connect(wash)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_stylebox_override("normal", button_style("normal", variant))
	btn.add_theme_stylebox_override("hover", button_style("hover", variant))
	btn.add_theme_stylebox_override("focus", button_style("focus", variant))
	btn.add_theme_stylebox_override("pressed", button_style("pressed", variant))
	btn.add_theme_stylebox_override("disabled", button_style("disabled", variant))
	btn.add_theme_color_override("font_color", PAPER)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.84, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.94, 0.74, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.98, 0.86, 0.58, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.48, 0.50, 0.50, 0.72))
	btn.set_meta("ink_ui_skin", SKIN_ID)
	btn.set_meta("ink_ui_variant", variant)


static func apply_buttons_recursive(node: Node, variant: String = "normal") -> void:
	if node == null:
		return
	for c in node.get_children():
		if c is Button and not c.has_meta("ink_ui_skin"):
			apply_button(c as Button, variant)
		apply_buttons_recursive(c, variant)


static func apply_title(label: Label) -> void:
	if label == null:
		return
	label.add_theme_color_override("font_color", Color(0.94, 0.86, 0.68, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.05, 0.72))
	label.add_theme_constant_override("outline_size", 2)
	label.set_meta("ink_ui_skin", SKIN_ID)


static func apply_scroll(scroll: ScrollContainer) -> void:
	if scroll == null:
		return
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	scroll.set_meta("ink_ui_skin", SKIN_ID)


static func make_divider() -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.name = "BronzeDiamondDivider"
	tr.texture = get_texture("divider")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(0.0, 9.0)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.set_meta("ink_ui_skin", SKIN_ID)
	return tr


static func make_slot_style(focused: bool, occupied: bool) -> StyleBox:
	var base_key: String = "slot"
	if is_kit_imported():
		var kit_focus: Texture2D = _kit_texture("slot_focus")
		if kit_focus != null and focused:
			base_key = "slot_focus"
		elif _kit_texture("slot") != null:
			base_key = "slot"
	var base: StyleBoxTexture = _texture_style(base_key, "slot_base_%s" % base_key, Vector4(9, 7, 9, 7))
	var sb: StyleBoxTexture = base.duplicate() as StyleBoxTexture
	if occupied and not focused:
		sb.modulate_color = Color(0.92, 0.94, 0.96, 1.0)
	elif not occupied and not focused:
		sb.modulate_color = Color(0.72, 0.78, 0.82, 0.88)
	elif focused:
		sb.modulate_color = Color(1.08, 1.04, 0.94, 1.0)
	else:
		sb.modulate_color = Color(1.0, 1.0, 1.0, 1.0)
	return sb


static func make_cell_style(focused: bool, occupied: bool) -> StyleBox:
	var base: StyleBoxTexture = _texture_style("inset", "cell_base", Vector4(3, 2, 3, 2))
	var sb: StyleBoxTexture = base.duplicate() as StyleBoxTexture
	if focused:
		sb.modulate_color = Color(1.55, 1.32, 0.88, 1.0)
	elif occupied:
		sb.modulate_color = Color(1.12, 1.14, 1.16, 1.0)
	else:
		sb.modulate_color = Color(0.74, 0.80, 0.84, 0.78)
	return sb


## V8.3 五阶稀有度统一访问
static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["common"]) as Color

static func rarity_label(rarity: String) -> String:
	return str(RARITY_LABELS.get(rarity, "凡品"))

static func rarity_hex(rarity: String) -> String:
	return rarity_color(rarity).to_html(false)

## 稀有度边框卡片/格子样式：≥2px 亮色外框 + 内侧稀有度微光底色；选中/聚焦为高对比琥珀亮框。
static func make_rarity_cell_style(rarity: String, focused: bool = false, occupied: bool = true, selected: bool = false) -> StyleBoxFlat:
	var rcol: Color = rarity_color(rarity)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 2.0
	sb.content_margin_right = 2.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	sb.set_meta("ink_ui_skin", SKIN_ID)
	sb.set_meta("rarity", rarity)
	if focused or selected:
		sb.border_color = FOCUS_AMBER
		sb.set_border_width_all(FOCUS_BORDER_PX)
		sb.bg_color = Color(0.075, 0.090, 0.108, 0.98).lerp(FOCUS_AMBER, 0.20).lerp(rcol, 0.10)
		sb.shadow_color = Color(FOCUS_AMBER.r, FOCUS_AMBER.g, FOCUS_AMBER.b, 0.55)
		sb.shadow_size = 3
		sb.set_meta("focus_frame", true)
		sb.set_meta("border_px", FOCUS_BORDER_PX)
		sb.set_meta("inner_glow", true)
	else:
		sb.border_color = rcol if occupied else Color(rcol.r, rcol.g, rcol.b, 0.55)
		sb.set_border_width_all(RARITY_BORDER_PX)
		sb.bg_color = Color(0.050, 0.066, 0.082, 0.97).lerp(rcol, 0.16 if occupied else 0.07)
		sb.shadow_color = Color(rcol.r, rcol.g, rcol.b, 0.34 if occupied else 0.16)
		sb.shadow_size = 2 if occupied else 1
		sb.set_meta("focus_frame", false)
		sb.set_meta("border_px", RARITY_BORDER_PX)
		sb.set_meta("inner_glow", true)
	return sb

## 装备槽 / 奖励卡使用的稍大圆角稀有度样式
static func make_rarity_card_style(rarity: String, focused: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = make_rarity_cell_style(rarity, focused, true, focused)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	if not focused:
		sb.set_border_width_all(2)
	return sb

## unique 朱砂赤红呼吸光边框层（挂在卡片/格子上，_process 中脉动 modulate.a）
static func make_unique_breath_overlay() -> Panel:
	var overlay: Panel = Panel.new()
	overlay.name = "UniqueBreathBorder"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = rarity_color("unique")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0.937255, 0.294118, 0.247059, 0.55)
	sb.shadow_size = 4
	overlay.add_theme_stylebox_override("panel", sb)
	overlay.set_meta("breath_border", true)
	overlay.set_meta("rarity", "unique")
	return overlay

## 统一图标底板：压暗/统一各来源图标背景方块（保留真实像素图标本体）
static func make_icon_plate(size: Vector2) -> Panel:
	var plate: Panel = Panel.new()
	plate.name = "IconPlate"
	plate.custom_minimum_size = size
	plate.size = size
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.022, 0.030, 0.040, 0.62)
	sb.border_color = Color(0.38, 0.44, 0.48, 0.38)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	plate.add_theme_stylebox_override("panel", sb)
	plate.set_meta("icon_plate", true)
	return plate
