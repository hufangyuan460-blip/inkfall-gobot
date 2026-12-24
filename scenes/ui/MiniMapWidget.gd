extends Control
class_name MiniMapWidget
## 《墨劫》V9.1 角落紧凑水墨小地图（T-032，挂入 GameHud 右上安全区）：
## - 尺寸紧凑克制 104×54 逻辑像素，UiThemeFactory「暗墨细铜框」九宫格半透明底 + 自定义绘制节点简图；
## - 显示当前章节房间节点/连线：已探索=暗墨铜框，未探索=虚线暗格，当前房=暖琥珀高亮 + 玩家相对位置脉动圆点；
## - 引魂灯（含 Boss 前哨灯台）图标：已解锁/已连通=暖琥珀亮菱标 + 柔光，未解锁/未到达=暗灰空心菱标；
## - 配对双向便捷传送点图标：已连通=暖琥珀亮菱标 + 配对两端细虚线连通，未连通/未解锁=暗灰锁闭小标；
## - 打开任意全屏/模态 UI（背包/暂停/灵盘/引魂灯/铸匠/盲女/对话/存档/GM/技能轮盘/处决/标题演出）时自动隐藏。

## V9.2 贴边右上角（x=480-4-104=372, y=4），其正下方 y=60 紧贴紧凑资源小条
const PANEL_POS: Vector2 = Vector2(372.0, 4.0)
const PANEL_SIZE: Vector2 = Vector2(104.0, 54.0)
const HEADER_H: float = 16.0
const LAMP_ROW_Y: float = 21.0
const NODE_TOP_Y: float = 26.0
const NODE_W: float = 16.0
const NODE_H: float = 10.0
const WARP_ROW_Y: float = 42.0
const LINK_Y: float = 46.5

const COL_WASH: Color = Color(0.030, 0.040, 0.050, 0.34)
const COL_DIVIDER: Color = Color(0.62, 0.50, 0.30, 0.55)
const COL_NODE_VISITED_FILL: Color = Color(0.090, 0.112, 0.135, 0.94)
const COL_NODE_VISITED_BORDER: Color = Color(0.66, 0.54, 0.34, 0.95)
const COL_NODE_UNVISITED_FILL: Color = Color(0.050, 0.062, 0.074, 0.62)
const COL_NODE_UNVISITED_BORDER: Color = Color(0.32, 0.36, 0.39, 0.62)
const COL_NODE_CURRENT_FILL: Color = Color(0.180, 0.140, 0.082, 0.96)
const COL_NODE_CURRENT_BORDER: Color = Color(1.0, 0.82, 0.46, 1.0)
const COL_AMBER: Color = Color(1.0, 0.80, 0.45, 1.0)
const COL_AMBER_BRIGHT: Color = Color(1.0, 0.92, 0.68, 1.0)
const COL_AMBER_HALO: Color = Color(1.0, 0.74, 0.36, 1.0)
const COL_GREY_LOCK: Color = Color(0.47, 0.51, 0.55, 0.94)
const COL_GREY_LOCK_INK: Color = Color(0.10, 0.12, 0.14, 0.95)
const COL_LINK_VISITED: Color = Color(0.66, 0.54, 0.34, 0.82)
const COL_LINK_DIM: Color = Color(0.30, 0.33, 0.36, 0.52)
const COL_DASH_AMBER: Color = Color(1.0, 0.80, 0.46, 0.84)
const COL_PLAYER: Color = Color(1.0, 0.94, 0.72, 1.0)
const COL_TEXT_BRONZE: Color = Color(0.92, 0.78, 0.52, 0.96)
const COL_TEXT_PAPER: Color = Color(0.86, 0.86, 0.80, 0.92)

var blocked_checker: Callable = Callable()

var _bg: Panel = null
var _canvas: Control = null
var _hidden_for_ui: bool = false
var _time: float = 0.0
var _pulse: float = 0.0
var _node_models: Array[Dictionary] = []
var _nodes_by_room: Dictionary = {}
var _pair_lines: Array[Dictionary] = []
var _player_marker: Dictionary = {}


func _ready() -> void:
	name = "MiniMapWidget"
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_meta("ink_ui_skin", UiThemeFactory.SKIN_ID)
	set_meta("ink_ui_variant", "inset")

	_bg = Panel.new()
	_bg.name = "MiniMapFrame"
	_bg.position = Vector2.ZERO
	_bg.size = PANEL_SIZE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_panel(_bg, "inset")
	_bg.modulate = Color(1.0, 1.0, 1.0, 0.86)
	add_child(_bg)

	_canvas = Control.new()
	_canvas.name = "MiniMapCanvas"
	_canvas.position = Vector2.ZERO
	_canvas.size = PANEL_SIZE
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_map)
	add_child(_canvas)


func set_blocked_checker(cb: Callable) -> void:
	blocked_checker = cb


func set_ui_blocked_now(blocked: bool) -> void:
	_hidden_for_ui = blocked
	visible = not blocked


func _process(delta: float) -> void:
	_time += delta
	_pulse = 0.5 + 0.5 * sin(_time * 3.0)
	var blocked: bool = false
	if blocked_checker.is_valid():
		blocked = bool(blocked_checker.call())
	_hidden_for_ui = blocked
	if visible == blocked:
		visible = not blocked
	if not visible or _canvas == null:
		return
	_canvas.queue_redraw()


# ---- 布局与状态模型（绘制与测试共用同一数据源） ----

func _rebuild_model() -> void:
	_node_models.clear()
	_nodes_by_room.clear()
	_pair_lines.clear()
	_player_marker = {}
	var ch_id: String = GameState.current_chapter_id
	var room_ids: Array[String] = DataLoader.get_chapter_room_ids(ch_id)
	if room_ids.is_empty():
		for r in DataLoader.get_all_rooms():
			if str(r.get("chapter_id", "")) == ch_id:
				room_ids.append(str(r.get("id", "")))
	var n: int = room_ids.size()
	if n <= 0:
		return
	var node_w: float = NODE_W
	var gap: float = 3.0 if n >= 5 else (6.0 if n == 4 else 8.0)
	var total_w: float = float(n) * node_w + float(maxi(0, n - 1)) * gap
	if total_w > PANEL_SIZE.x - 10.0:
		node_w = clampf((PANEL_SIZE.x - 10.0 - float(maxi(0, n - 1)) * gap) / float(n), 8.0, NODE_W)
		total_w = float(n) * node_w + float(maxi(0, n - 1)) * gap
	var x_cursor: float = (PANEL_SIZE.x - total_w) * 0.5
	var cur_room: String = DataLoader.resolve_room_id(GameState.current_room_id)
	var player_x: float = 0.0
	var has_player_x: bool = false
	if is_inside_tree():
		for pnode in get_tree().get_nodes_in_group("player"):
			if pnode is Node2D and is_instance_valid(pnode):
				player_x = (pnode as Node2D).global_position.x
				has_player_x = true
				break

	for i in range(n):
		var raw_id: String = str(room_ids[i])
		var rid: String = DataLoader.resolve_room_id(raw_id)
		var r: Dictionary = DataLoader.get_room(rid)
		var rect: Rect2 = Rect2(x_cursor, NODE_TOP_Y, node_w, NODE_H)
		var center: Vector2 = rect.get_center()
		var visited: bool = bool(GameState.visited_rooms.get(rid, false)) or bool(GameState.visited_rooms.get(raw_id, false))
		var is_current: bool = rid == cur_room
		if is_current:
			visited = true
		var lamp_exists: bool = _room_has_teleport_lamp(r)
		var lamp_unlocked: bool = lamp_exists and GameState.is_teleport_unlocked(rid)
		var left_id: String = str(r.get("left_room", ""))
		var right_id: String = str(r.get("right_room", ""))
		var warp_entries: Array[Dictionary] = []
		var warp_src: Array[Dictionary] = DataLoader.get_warp_points_for_room(rid)
		for j in range(warp_src.size()):
			var wp: Dictionary = warp_src[j]
			var pid: String = str(wp.get("pair_id", ""))
			var w_unlocked: bool = GameState.is_warp_pair_unlocked(pid)
			var off: float = 0.0
			if warp_src.size() > 1:
				off = (float(j) - float(warp_src.size() - 1) * 0.5) * 9.0
			warp_entries.append({
				"pair_id": pid,
				"end": str(wp.get("end", "a")),
				"label": str(wp.get("label", "")),
				"room_id": rid,
				"unlocked": w_unlocked,
				"state": "lit" if w_unlocked else "locked",
				"pos": Vector2(center.x + off, WARP_ROW_Y),
			})
		var model: Dictionary = {
			"room_id": rid,
			"name": str(r.get("name", rid)),
			"rect": rect,
			"center": center,
			"visited": visited,
			"is_current": is_current,
			"left_room": DataLoader.resolve_room_id(left_id) if not left_id.is_empty() else "",
			"right_room": DataLoader.resolve_room_id(right_id) if not right_id.is_empty() else "",
			"lamp_exists": lamp_exists,
			"lamp_unlocked": lamp_unlocked,
			"lamp_state": "none" if not lamp_exists else ("lit" if lamp_unlocked else "locked"),
			"lamp_pos": Vector2(center.x, LAMP_ROW_Y),
			"warps": warp_entries,
		}
		_node_models.append(model)
		_nodes_by_room[rid] = model
		x_cursor += node_w + gap

	# 已连通配对传送点：两端暖琥珀亮标之间绘制细虚线（同章两端均在图上时）
	for pair_v in DataLoader.get_warp_pairs():
		var pair: Dictionary = pair_v as Dictionary
		var pid2: String = str(pair.get("pair_id", ""))
		if str(pair.get("chapter_id", "")) != ch_id:
			continue
		if not GameState.is_warp_pair_unlocked(pid2):
			continue
		var ra: String = DataLoader.resolve_room_id(str((pair.get("point_a", {}) as Dictionary).get("room_id", "")))
		var rb: String = DataLoader.resolve_room_id(str((pair.get("point_b", {}) as Dictionary).get("room_id", "")))
		var pos_a: Vector2 = _find_warp_pos(ra, "a")
		var pos_b: Vector2 = _find_warp_pos(rb, "b")
		if pos_a == Vector2.ZERO or pos_b == Vector2.ZERO:
			continue
		_pair_lines.append({"pair_id": pid2, "from": pos_a, "to": pos_b, "a_room": ra, "b_room": rb})

	# 玩家当前所在位置高亮标记：当前房节点内按 x/room_width 相对位置落点
	var cur_model: Dictionary = _nodes_by_room.get(cur_room, {}) as Dictionary
	if not cur_model.is_empty():
		var c_rect: Rect2 = cur_model["rect"] as Rect2
		var r_width: float = maxf(1.0, float((DataLoader.get_room(cur_room) as Dictionary).get("width", 1.0)))
		var rel: float = clampf(player_x / r_width, 0.0, 1.0) if has_player_x else 0.5
		var px: float = c_rect.position.x + 2.0 + rel * maxf(1.0, c_rect.size.x - 4.0)
		var py: float = c_rect.position.y + c_rect.size.y * 0.5
		_player_marker = {"room_id": cur_room, "rel_x": rel, "pos": Vector2(px, py)}


func _find_warp_pos(room_id: String, end_key: String) -> Vector2:
	var model: Dictionary = _nodes_by_room.get(room_id, {}) as Dictionary
	if model.is_empty():
		return Vector2.ZERO
	for wp_v in (model.get("warps", []) as Array):
		var wp: Dictionary = wp_v as Dictionary
		if str(wp.get("end", "")) == end_key:
			return wp.get("pos", Vector2.ZERO) as Vector2
	return Vector2.ZERO


static func _room_has_teleport_lamp(room: Dictionary) -> bool:
	if room.is_empty():
		return false
	if bool(room.get("has_shrine_lamp", false)):
		return true
	var bc: Variant = room.get("boss_checkpoint", null)
	return typeof(bc) == TYPE_DICTIONARY and not (bc as Dictionary).is_empty()


# ---- 自定义水墨绘制 ----

func _draw_map() -> void:
	if _canvas == null:
		return
	_rebuild_model()
	var c: Control = _canvas
	# 半透明暗墨蒙层（九宫格铜框内再压出通透水墨感）
	c.draw_rect(Rect2(2.0, 2.0, PANEL_SIZE.x - 4.0, PANEL_SIZE.y - 4.0), COL_WASH)

	# 顶部：章节短名 + 当前景短名
	var font: Font = c.get_theme_default_font()
	if font != null:
		var ch_short: String = _chapter_short_name(GameState.current_chapter_id)
		var room_short: String = _room_short_name(GameState.current_room_id)
		c.draw_string(font, Vector2(5.0, 13), ch_short, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, COL_TEXT_BRONZE)
		var rw: float = font.get_string_size(room_short, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x
		c.draw_string(font, Vector2(PANEL_SIZE.x - 5.0 - rw, 13), room_short, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, COL_TEXT_PAPER)
	c.draw_line(Vector2(4.0, HEADER_H), Vector2(PANEL_SIZE.x - 4.0, HEADER_H), COL_DIVIDER, 0.6)

	# 房间连线（数据驱动：仅相邻且互为左右通路的房间才连线）
	for i in range(_node_models.size() - 1):
		var a: Dictionary = _node_models[i]
		var b: Dictionary = _node_models[i + 1]
		var a_rect: Rect2 = a["rect"] as Rect2
		var b_rect: Rect2 = b["rect"] as Rect2
		var linked: bool = str(a.get("right_room", "")) == str(b.get("room_id", "")) or str(b.get("left_room", "")) == str(a.get("room_id", ""))
		if not linked:
			continue
		var both_visited: bool = bool(a.get("visited", false)) and bool(b.get("visited", false))
		var ly: float = a_rect.position.y + a_rect.size.y * 0.5
		c.draw_line(Vector2(a_rect.end.x + 0.5, ly), Vector2(b_rect.position.x - 0.5, ly), COL_LINK_VISITED if both_visited else COL_LINK_DIM, 1.0 if both_visited else 0.7)

	# 房间节点
	for model_v in _node_models:
		_draw_room_node(c, model_v as Dictionary)

	# 引魂灯 / Boss 前哨灯台图标
	for model_v in _node_models:
		var model: Dictionary = model_v as Dictionary
		if bool(model.get("lamp_exists", false)):
			_draw_lamp_icon(c, model)

	# 已连通配对虚线 → 两端传送点图标（暖琥珀亮标 / 暗灰锁闭小标）
	for line_v in _pair_lines:
		var line: Dictionary = line_v as Dictionary
		_draw_pair_link(c, line.get("from", Vector2.ZERO) as Vector2, line.get("to", Vector2.ZERO) as Vector2)
	for model_v in _node_models:
		var model2: Dictionary = model_v as Dictionary
		for wp_v in (model2.get("warps", []) as Array):
			_draw_warp_icon(c, wp_v as Dictionary)

	# 玩家当前位置脉动圆点
	if not _player_marker.is_empty():
		_draw_player_marker(c)


func _draw_room_node(c: Control, model: Dictionary) -> void:
	var rect: Rect2 = model["rect"] as Rect2
	var visited: bool = bool(model.get("visited", false))
	var is_current: bool = bool(model.get("is_current", false))
	if is_current:
		c.draw_rect(Rect2(rect.position - Vector2(1.5, 1.5), rect.size + Vector2(3.0, 3.0)), Color(COL_AMBER_HALO.r, COL_AMBER_HALO.g, COL_AMBER_HALO.b, 0.14 + 0.12 * _pulse))
		c.draw_rect(rect, COL_NODE_CURRENT_FILL)
		c.draw_rect(rect, COL_NODE_CURRENT_BORDER, false, 1.0)
		var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]
		for corner in corners:
			c.draw_rect(Rect2(corner - Vector2(0.6, 0.6), Vector2(1.2, 1.2)), COL_AMBER_BRIGHT)
	elif visited:
		c.draw_rect(rect, COL_NODE_VISITED_FILL)
		c.draw_rect(rect, COL_NODE_VISITED_BORDER, false, 1.0)
	else:
		c.draw_rect(rect, COL_NODE_UNVISITED_FILL)
		_draw_dashed_rect_outline(c, rect, COL_NODE_UNVISITED_BORDER)


func _draw_lamp_icon(c: Control, model: Dictionary) -> void:
	var pos: Vector2 = model.get("lamp_pos", Vector2.ZERO) as Vector2
	var unlocked: bool = bool(model.get("lamp_unlocked", false))
	if unlocked:
		var halo_r: float = 4.0 + 0.5 * _pulse
		c.draw_circle(pos, halo_r, Color(COL_AMBER_HALO.r, COL_AMBER_HALO.g, COL_AMBER_HALO.b, 0.16 + 0.12 * _pulse))
		_draw_diamond(c, pos, 2.6, COL_AMBER, true)
		_draw_diamond(c, pos, 1.05, COL_AMBER_BRIGHT, true)
	else:
		_draw_diamond(c, pos, 2.6, COL_GREY_LOCK, true)
		_draw_diamond(c, pos, 1.25, COL_GREY_LOCK_INK, true)


func _draw_warp_icon(c: Control, wp: Dictionary) -> void:
	var pos: Vector2 = wp.get("pos", Vector2.ZERO) as Vector2
	var unlocked: bool = bool(wp.get("unlocked", false))
	if unlocked:
		c.draw_circle(pos, 4.2 + 0.5 * _pulse, Color(COL_AMBER_HALO.r, COL_AMBER_HALO.g, COL_AMBER_HALO.b, 0.16 + 0.12 * _pulse))
		_draw_diamond(c, pos, 2.8, COL_AMBER, true)
		_draw_diamond(c, pos, 1.15, COL_AMBER_BRIGHT, true)
	else:
		# 暗灰锁闭小标：锁体 + 锁梁（已到达未连通 / 未解锁节点统一暗灰锁闭）
		var body: Rect2 = Rect2(pos.x - 2.0, pos.y - 0.4, 4.0, 3.3)
		c.draw_rect(body, COL_GREY_LOCK)
		c.draw_rect(body, COL_GREY_LOCK_INK, false, 0.5)
		var pts: PackedVector2Array = PackedVector2Array()
		for k in range(7):
			var ang: float = PI + float(k) / 6.0 * PI
			pts.append(pos + Vector2(cos(ang) * 1.75, -0.4 + sin(ang) * 1.75))
		c.draw_polyline(pts, COL_GREY_LOCK, 0.9)


func _draw_pair_link(c: Control, a: Vector2, b: Vector2) -> void:
	# 端点垂直短引线 + 水平细虚线
	c.draw_line(Vector2(a.x, a.y + 3.2), Vector2(a.x, LINK_Y), COL_DASH_AMBER, 0.7)
	c.draw_line(Vector2(b.x, b.y + 3.2), Vector2(b.x, LINK_Y), COL_DASH_AMBER, 0.7)
	var x0: float = minf(a.x, b.x)
	var x1: float = maxf(a.x, b.x)
	var x: float = x0
	while x < x1:
		var xe: float = minf(x + 2.2, x1)
		c.draw_line(Vector2(x, LINK_Y), Vector2(xe, LINK_Y), COL_DASH_AMBER, 0.8)
		x += 3.4


func _draw_player_marker(c: Control) -> void:
	var pos: Vector2 = _player_marker.get("pos", Vector2.ZERO) as Vector2
	c.draw_circle(pos, 3.2, Color(COL_AMBER_HALO.r, COL_AMBER_HALO.g, COL_AMBER_HALO.b, 0.26 + 0.20 * _pulse))
	c.draw_circle(pos, 1.45, COL_PLAYER)
	c.draw_arc(pos, 2.3 + 0.5 * _pulse, 0.0, TAU, 14, Color(1.0, 0.86, 0.52, 0.78), 0.6)


func _draw_diamond(c: Control, center: Vector2, radius: float, color: Color, filled: bool) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
	if filled:
		c.draw_colored_polygon(pts, color)
	else:
		var loop: PackedVector2Array = PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		c.draw_polyline(loop, color, 0.9)


func _draw_dashed_rect_outline(c: Control, rect: Rect2, color: Color) -> void:
	# 四边短虚线（未探索暗格）
	var dash: float = 1.8
	var step: float = 3.6
	var x: float = rect.position.x
	while x < rect.end.x:
		var xe: float = minf(x + dash, rect.end.x)
		c.draw_line(Vector2(x, rect.position.y), Vector2(xe, rect.position.y), color, 0.7)
		c.draw_line(Vector2(x, rect.end.y), Vector2(xe, rect.end.y), color, 0.7)
		x += step
	var y: float = rect.position.y
	while y < rect.end.y:
		var ye: float = minf(y + dash, rect.end.y)
		c.draw_line(Vector2(rect.position.x, y), Vector2(rect.position.x, ye), color, 0.7)
		c.draw_line(Vector2(rect.end.x, y), Vector2(rect.end.x, ye), color, 0.7)
		y += step


static func _chapter_short_name(chapter_id: String) -> String:
	match chapter_id:
		"ch0_prologue":
			return "序章"
		"ch1":
			return "卷一"
		"ch2":
			return "卷二"
		"ch3":
			return "卷三"
		_:
			return chapter_id


static func _room_short_name(room_id: String) -> String:
	var r: Dictionary = DataLoader.get_room(room_id)
	var nm: String = str(r.get("name", room_id))
	return compact_room_name(nm)


static func compact_room_name(nm: String) -> String:
	var parts: PackedStringArray = nm.split(" · ")
	var tail: String = parts[1] if parts.size() >= 2 else parts[0]
	var sub: PackedStringArray = tail.split("·")
	return sub[0].split("与")[0].strip_edges()


# ---- 测试/外部只读查询 API ----

func get_minimap_rect() -> Rect2:
	var p: Vector2 = global_position if is_inside_tree() else position
	return Rect2(p, PANEL_SIZE)


func get_room_nodes() -> Array[Dictionary]:
	_rebuild_model()
	return _node_models.duplicate(true)


func get_room_node(room_id: String) -> Dictionary:
	_rebuild_model()
	var rid: String = DataLoader.resolve_room_id(room_id)
	if _nodes_by_room.has(rid):
		return (_nodes_by_room[rid] as Dictionary).duplicate(true)
	return {}


func get_player_marker() -> Dictionary:
	_rebuild_model()
	return _player_marker.duplicate(true)


func get_pair_links() -> Array[Dictionary]:
	_rebuild_model()
	return _pair_lines.duplicate(true)


func get_lamp_state(room_id: String) -> String:
	return str(get_room_node(room_id).get("lamp_state", "none"))


func get_warp_state(pair_id: String, end_key: String) -> String:
	_rebuild_model()
	for model_v in _node_models:
		for wp_v in ((model_v as Dictionary).get("warps", []) as Array):
			var wp: Dictionary = wp_v as Dictionary
			if str(wp.get("pair_id", "")) == pair_id and str(wp.get("end", "")) == end_key:
				return "lit" if bool(wp.get("unlocked", false)) else "locked"
	return "none"


func get_current_room_highlight() -> String:
	_rebuild_model()
	for model_v in _node_models:
		if bool((model_v as Dictionary).get("is_current", false)):
			return str((model_v as Dictionary).get("room_id", ""))
	return ""


func is_hidden_by_ui() -> bool:
	return _hidden_for_ui
