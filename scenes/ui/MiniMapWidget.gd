extends Control
class_name MiniMapWidget
## 《墨劫》右上角极简暗墨 14 图小地图（适配 480×270 像素视口，挂入 GameHud 右上安全区）：
## - 保持 104×54 逻辑像素于 (372, 4)，正下方 y=60 紧贴紧凑资源小条，零重叠零溢出；
## - 第一章 14 房按 rooms.json `minimap_grid` 以 6×3 正交拓扑呈现 4 大子区 + 荒灯亭；
##   序章等单行章节自动沿用经典单行简图；
## - 打开任意全屏/模态 UI、技能轮盘、处决/标题演出时自动隐藏；标题使用 9px 原生点阵字。

const PANEL_POS: Vector2 = Vector2(372.0, 4.0)
const PANEL_SIZE: Vector2 = Vector2(104.0, 54.0)
const HEADER_FONT_PX := 9
const HEADER_H: float = 15.0
const HEADER_H_LINEAR: float = 16.0
const LAMP_ROW_Y: float = 21.0
const NODE_TOP_Y: float = 26.0
const NODE_W: float = 16.0
const NODE_H: float = 10.0
const WARP_ROW_Y: float = 44.0
const LINK_Y: float = 49.0

const COL_WASH: Color = Color(0.030, 0.040, 0.050, 0.36)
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
const COL_LINK_VISITED: Color = Color(0.66, 0.54, 0.34, 0.84)
const COL_LINK_DIM: Color = Color(0.30, 0.33, 0.36, 0.54)
const COL_DASH_AMBER: Color = Color(1.0, 0.80, 0.46, 0.78)
const COL_PLAYER: Color = Color(1.0, 0.94, 0.72, 1.0)
const COL_TEXT_BRONZE: Color = Color(0.92, 0.78, 0.52, 0.96)
const COL_TEXT_PAPER: Color = Color(0.86, 0.86, 0.80, 0.92)

const SUBZONE_BORDERS: Dictionary = {
	"hub": Color(0.82, 0.66, 0.38, 0.96),
	"mountain_steps": Color(0.68, 0.58, 0.38, 0.94),
	"bamboo_well": Color(0.42, 0.66, 0.60, 0.94),
	"ferry_marsh": Color(0.46, 0.62, 0.72, 0.94),
	"broken_bridge": Color(0.76, 0.44, 0.34, 0.94),
}

var blocked_checker: Callable = Callable()

var _bg: Panel = null
var _canvas: Control = null
var _hidden_for_ui: bool = false
var _time: float = 0.0
var _pulse: float = 0.0
var _is_grid_mode: bool = false
var _node_models: Array[Dictionary] = []
var _nodes_by_room: Dictionary = {}
var _room_edges: Array[Dictionary] = []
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


func _rebuild_model() -> void:
	_node_models.clear()
	_nodes_by_room.clear()
	_room_edges.clear()
	_pair_lines.clear()
	_player_marker = {}
	_is_grid_mode = false

	var ch_id: String = GameState.current_chapter_id
	var room_ids: Array[String] = DataLoader.get_chapter_room_ids(ch_id)
	if room_ids.is_empty():
		for r in DataLoader.get_all_rooms():
			if str(r.get("chapter_id", "")) == ch_id:
				room_ids.append(str(r.get("id", "")))
	var n: int = room_ids.size()
	if n <= 0:
		return

	var max_col: int = 0
	var max_row: int = 0
	var grid_count: int = 0
	for raw_id in room_ids:
		var r_chk: Dictionary = DataLoader.get_room(raw_id)
		var g_v: Variant = r_chk.get("minimap_grid", null)
		if typeof(g_v) == TYPE_ARRAY and (g_v as Array).size() >= 2:
			grid_count += 1
			max_col = maxi(max_col, int((g_v as Array)[0]))
			max_row = maxi(max_row, int((g_v as Array)[1]))
	_is_grid_mode = (grid_count == n and (max_row > 0 or n > 6))

	var cur_room: String = DataLoader.resolve_room_id(GameState.current_room_id)
	var player_x: float = 0.0
	var has_player_x: bool = false
	if is_inside_tree():
		for pnode in get_tree().get_nodes_in_group("player"):
			if pnode is Node2D and is_instance_valid(pnode):
				player_x = (pnode as Node2D).global_position.x
				has_player_x = true
				break

	if _is_grid_mode:
		_build_grid_nodes(room_ids, max_col + 1, max_row + 1, cur_room)
	else:
		_build_linear_nodes(room_ids, cur_room)

	_fit_explored_rooms()
	var seen_edges: Dictionary = {}
	for model_v in _node_models:
		var m: Dictionary = model_v as Dictionary
		var rid_a: String = str(m.get("room_id", ""))
		for ex_v in DataLoader.get_room_exits(rid_a):
			var ex: Dictionary = ex_v as Dictionary
			var rid_b: String = DataLoader.resolve_room_id(str(ex.get("target_room", "")))
			if not _nodes_by_room.has(rid_b) or rid_a == rid_b:
				continue
			var key: String = "%s|%s" % [rid_a, rid_b] if rid_a < rid_b else "%s|%s" % [rid_b, rid_a]
			if seen_edges.has(key):
				continue
			seen_edges[key] = true
			var ma: Dictionary = _nodes_by_room[rid_a] as Dictionary
			var mb: Dictionary = _nodes_by_room[rid_b] as Dictionary
			_room_edges.append({
				"a": rid_a,
				"b": rid_b,
				"rect_a": ma["rect"],
				"rect_b": mb["rect"],
				"visited": bool(ma.get("visited", false)) and bool(mb.get("visited", false)),
				"gated": not str(ex.get("requires_consumed_id", "")).is_empty(),
			})

	for pair_v in DataLoader.get_warp_pairs():
		var pair: Dictionary = pair_v as Dictionary
		var pid2: String = str(pair.get("pair_id", ""))
		if str(pair.get("chapter_id", "")) != ch_id:
			continue
		if not GameState.is_warp_pair_unlocked(pid2):
			continue
		var ra: String = DataLoader.resolve_room_id(str((pair.get("point_a", {}) as Dictionary).get("room_id", "")))
		var rb: String = DataLoader.resolve_room_id(str((pair.get("point_b", {}) as Dictionary).get("room_id", "")))
		var pos_a: Vector2 = _find_warp_pos(ra, pid2, "a")
		var pos_b: Vector2 = _find_warp_pos(rb, pid2, "b")
		if pos_a == Vector2.ZERO or pos_b == Vector2.ZERO:
			continue
		_pair_lines.append({"pair_id": pid2, "from": pos_a, "to": pos_b, "a_room": ra, "b_room": rb})

	var cur_model: Dictionary = _nodes_by_room.get(cur_room, {}) as Dictionary
	if not cur_model.is_empty():
		var c_rect: Rect2 = cur_model["rect"] as Rect2
		var r_width: float = maxf(1.0, float((DataLoader.get_room(cur_room) as Dictionary).get("width", 1.0)))
		var rel: float = clampf(player_x / r_width, 0.0, 1.0) if has_player_x else 0.5
		var pad_x: float = 1.5
		var px: float = c_rect.position.x + pad_x + rel * maxf(1.0, c_rect.size.x - pad_x * 2.0)
		var py: float = c_rect.position.y + c_rect.size.y * 0.5
		_player_marker = {"room_id": cur_room, "rel_x": rel, "pos": Vector2(px, py)}


# Keep the complete topology for queries and unlock state. Project only the
# explored bounds, then attach the marker, edges, lamps and pairs to that grid.
func _fit_explored_rooms() -> void:
	var bounds := Rect2()
	for model in _node_models:
		if model.visited:
			bounds = bounds.merge(model.rect) if bounds.has_area() else model.rect
	if not bounds.has_area():
		return
	var area := Rect2(6, 20, 92, 29) if _is_grid_mode else Rect2(6, 24, 92, 16)
	var factor := area.size / bounds.size
	for model in _node_models:
		if not model.visited:
			continue
		var old: Rect2 = model.rect
		var p := (area.position + (old.position - bounds.position) * factor).round()
		var end := (area.position + (old.end - bounds.position) * factor).round()
		var rect := Rect2(p, end - p)
		model.rect = rect
		model.center = rect.get_center()
		model.lamp_pos = Vector2(p.x + 2, p.y) if _is_grid_mode else Vector2(rect.get_center().x, LAMP_ROW_Y)
		for wp in model.warps:
			if _is_grid_mode:
				wp.pos = rect.end + (wp.pos - old.end)
			else:
				wp.pos.x += rect.get_center().x - old.get_center().x


func _build_grid_nodes(room_ids: Array[String], cols: int, rows: int, cur_room: String) -> void:
	var pad_l: float = 5.0
	var pad_r: float = 5.0
	var pad_t: float = HEADER_H + 2.0
	var pad_b: float = 3.0
	var avail_w: float = PANEL_SIZE.x - pad_l - pad_r
	var avail_h: float = PANEL_SIZE.y - pad_t - pad_b
	var gap_x: float = 4.0
	var gap_y: float = 4.0
	var cell_w: float = floorf(clampf((avail_w - float(maxi(0, cols - 1)) * gap_x) / float(maxi(1, cols)), 8.0, 14.0))
	var cell_h: float = floorf(clampf((avail_h - float(maxi(0, rows - 1)) * gap_y) / float(maxi(1, rows)), 6.0, 10.0))
	var grid_w: float = float(cols) * cell_w + float(maxi(0, cols - 1)) * gap_x
	var grid_h: float = float(rows) * cell_h + float(maxi(0, rows - 1)) * gap_y
	var origin_x: float = floorf((PANEL_SIZE.x - grid_w) * 0.5)
	var origin_y: float = floorf(pad_t + (avail_h - grid_h) * 0.5)

	for raw_id in room_ids:
		var rid: String = DataLoader.resolve_room_id(raw_id)
		var r: Dictionary = DataLoader.get_room(rid)
		var g_arr: Array = r.get("minimap_grid", [0, 0]) as Array
		var gc: int = int(g_arr[0])
		var gr: int = int(g_arr[1])
		var rect: Rect2 = Rect2(
			origin_x + float(gc) * (cell_w + gap_x),
			origin_y + float(gr) * (cell_h + gap_y),
			cell_w,
			cell_h
		)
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
		var wcount: int = warp_src.size()
		for j in range(wcount):
			var wp: Dictionary = warp_src[j]
			var pid: String = str(wp.get("pair_id", ""))
			var w_unlocked: bool = GameState.is_warp_pair_unlocked(pid)
			var step_x: float = 3.2
			var start_wx: float = rect.end.x - 2.0 - float(maxi(0, wcount - 1)) * step_x
			warp_entries.append({
				"pair_id": pid,
				"end": str(wp.get("end", "a")),
				"label": str(wp.get("label", "")),
				"room_id": rid,
				"unlocked": w_unlocked,
				"state": "lit" if w_unlocked else "locked",
				"pos": Vector2(start_wx + float(j) * step_x, rect.end.y),
			})
		var model: Dictionary = {
			"room_id": rid,
			"name": str(r.get("name", rid)),
			"subzone": str(r.get("subzone", "main")),
			"grid": [gc, gr],
			"rect": rect,
			"center": center,
			"visited": visited,
			"is_current": is_current,
			"left_room": DataLoader.resolve_room_id(left_id) if not left_id.is_empty() else "",
			"right_room": DataLoader.resolve_room_id(right_id) if not right_id.is_empty() else "",
			"lamp_exists": lamp_exists,
			"lamp_unlocked": lamp_unlocked,
			"lamp_state": "none" if not lamp_exists else ("lit" if lamp_unlocked else "locked"),
			"lamp_pos": Vector2(rect.position.x + 2.0, rect.position.y),
			"warps": warp_entries,
		}
		_node_models.append(model)
		_nodes_by_room[rid] = model


func _build_linear_nodes(room_ids: Array[String], cur_room: String) -> void:
	var n: int = room_ids.size()
	var node_w: float = NODE_W
	var gap: float = 3.0 if n >= 5 else (6.0 if n == 4 else 8.0)
	var total_w: float = float(n) * node_w + float(maxi(0, n - 1)) * gap
	if total_w > PANEL_SIZE.x - 10.0:
		node_w = clampf((PANEL_SIZE.x - 10.0 - float(maxi(0, n - 1)) * gap) / float(n), 8.0, NODE_W)
		total_w = float(n) * node_w + float(maxi(0, n - 1)) * gap
	var x_cursor: float = (PANEL_SIZE.x - total_w) * 0.5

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
			"subzone": str(r.get("subzone", "prologue")),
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


func _find_warp_pos(room_id: String, pair_id: String, end_key: String) -> Vector2:
	var model: Dictionary = _nodes_by_room.get(room_id, {}) as Dictionary
	if model.is_empty():
		return Vector2.ZERO
	for wp_v in (model.get("warps", []) as Array):
		var wp: Dictionary = wp_v as Dictionary
		if str(wp.get("pair_id", "")) == pair_id and str(wp.get("end", "")) == end_key:
			return wp.get("pos", Vector2.ZERO) as Vector2
	return Vector2.ZERO


static func _room_has_teleport_lamp(room: Dictionary) -> bool:
	if room.is_empty():
		return false
	if bool(room.get("has_shrine_lamp", false)):
		return true
	var bc: Variant = room.get("boss_checkpoint", null)
	return typeof(bc) == TYPE_DICTIONARY and not (bc as Dictionary).is_empty()


# Shared hand-drawn 9x9 strikes for every chapter and room in rooms.json.
# Each row uses bit 8 at the left. Keep a one-pixel advance between glyphs.
const HEADER_ROWS := {
	"一": [0x000, 0x000, 0x000, 0x000, 0x1ff, 0x000, 0x000, 0x000, 0x000],
	"中": [0x010, 0x010, 0x1ff, 0x111, 0x111, 0x1ff, 0x010, 0x010, 0x010],
	"云": [0x000, 0x0fe, 0x000, 0x1ff, 0x020, 0x040, 0x088, 0x104, 0x1fa],
	"井": [0x044, 0x044, 0x1ff, 0x044, 0x044, 0x1ff, 0x044, 0x084, 0x104],
	"全": [0x010, 0x028, 0x044, 0x1bb, 0x010, 0x07c, 0x010, 0x010, 0x1ff],
	"冢": [0x1ff, 0x101, 0x07c, 0x020, 0x0d4, 0x02a, 0x0d4, 0x032, 0x0c9],
	"前": [0x044, 0x028, 0x1ff, 0x000, 0x1e1, 0x12d, 0x1ed, 0x121, 0x163],
	"剑": [0x021, 0x055, 0x08d, 0x175, 0x005, 0x155, 0x0a5, 0x009, 0x1f3],
	"区": [0x1ff, 0x100, 0x144, 0x128, 0x110, 0x128, 0x144, 0x100, 0x1ff],
	"卷": [0x054, 0x010, 0x0fe, 0x028, 0x1ff, 0x082, 0x17d, 0x044, 0x07e],
	"古": [0x010, 0x010, 0x1ff, 0x010, 0x010, 0x0fe, 0x082, 0x082, 0x0fe],
	"台": [0x020, 0x040, 0x088, 0x104, 0x1fe, 0x000, 0x0fe, 0x082, 0x0fe],
	"哨": [0x015, 0x1c4, 0x15f, 0x151, 0x15f, 0x151, 0x15f, 0x1d1, 0x013],
	"境": [0x004, 0x09f, 0x08a, 0x1df, 0x091, 0x09f, 0x0ca, 0x04a, 0x113],
	"墙": [0x044, 0x05f, 0x0de, 0x144, 0x07f, 0x051, 0x15d, 0x191, 0x01f],
	"墨": [0x0fe, 0x0aa, 0x0fe, 0x010, 0x1ff, 0x0aa, 0x010, 0x07c, 0x1ff],
	"外": [0x084, 0x084, 0x0e4, 0x126, 0x065, 0x0a4, 0x044, 0x084, 0x104],
	"安": [0x010, 0x1ff, 0x101, 0x020, 0x1ff, 0x044, 0x038, 0x02c, 0x0c2],
	"室": [0x010, 0x1ff, 0x101, 0x07c, 0x024, 0x07e, 0x010, 0x07c, 0x1ff],
	"山": [0x010, 0x010, 0x010, 0x111, 0x111, 0x111, 0x111, 0x1ff, 0x101],
	"序": [0x010, 0x0ff, 0x080, 0x0be, 0x094, 0x088, 0x0ff, 0x089, 0x118],
	"底": [0x010, 0x0ff, 0x080, 0x0bc, 0x0a8, 0x0bf, 0x0a4, 0x0a5, 0x132],
	"廊": [0x010, 0x0ff, 0x0a0, 0x0fb, 0x0aa, 0x0fb, 0x0a9, 0x0b3, 0x12a],
	"弃": [0x010, 0x1ff, 0x048, 0x084, 0x1fe, 0x044, 0x1ff, 0x044, 0x084],
	"断": [0x151, 0x176, 0x124, 0x1f7, 0x125, 0x175, 0x1ad, 0x1f5, 0x009],
	"林": [0x084, 0x084, 0x1df, 0x084, 0x0ce, 0x18e, 0x195, 0x084, 0x084],
	"枯": [0x084, 0x084, 0x1df, 0x084, 0x0c4, 0x19f, 0x191, 0x091, 0x09f],
	"栖": [0x09f, 0x08a, 0x1df, 0x09b, 0x0db, 0x195, 0x191, 0x091, 0x09f],
	"桥": [0x08e, 0x084, 0x1df, 0x08a, 0x0d1, 0x18a, 0x18a, 0x08a, 0x092],
	"楼": [0x095, 0x08e, 0x1df, 0x08e, 0x0d5, 0x19f, 0x18a, 0x08c, 0x093],
	"残": [0x1c9, 0x088, 0x09f, 0x0c4, 0x15f, 0x0c5, 0x046, 0x08b, 0x111],
	"水": [0x010, 0x010, 0x1d2, 0x054, 0x058, 0x094, 0x092, 0x111, 0x030],
	"沉": [0x104, 0x09f, 0x011, 0x10e, 0x08a, 0x00a, 0x08a, 0x10b, 0x111],
	"浅": [0x109, 0x088, 0x01f, 0x104, 0x09f, 0x005, 0x086, 0x10b, 0x111],
	"渡": [0x104, 0x09f, 0x01a, 0x15f, 0x09a, 0x01e, 0x095, 0x112, 0x12d],
	"溪": [0x107, 0x09a, 0x015, 0x108, 0x09e, 0x005, 0x09f, 0x104, 0x11b],
	"滩": [0x104, 0x075, 0x117, 0x057, 0x054, 0x137, 0x054, 0x0b4, 0x137],
	"牌": [0x144, 0x15f, 0x1d5, 0x11f, 0x115, 0x1df, 0x14a, 0x17f, 0x102],
	"石": [0x1ff, 0x040, 0x040, 0x080, 0x0fe, 0x182, 0x082, 0x082, 0x0fe],
	"碑": [0x004, 0x1df, 0x095, 0x09f, 0x115, 0x15f, 0x1ca, 0x1ff, 0x042],
	"禁": [0x044, 0x1ff, 0x0ee, 0x155, 0x000, 0x0fe, 0x000, 0x1ff, 0x092],
	"秘": [0x0c8, 0x085, 0x1c9, 0x08a, 0x0da, 0x18c, 0x195, 0x089, 0x08e],
	"窟": [0x010, 0x1ff, 0x145, 0x0fe, 0x0fe, 0x0ba, 0x0be, 0x0aa, 0x13e],
	"章": [0x010, 0x0fe, 0x044, 0x1ff, 0x082, 0x0fe, 0x010, 0x1ff, 0x010],
	"竹": [0x088, 0x088, 0x0ef, 0x14a, 0x042, 0x042, 0x042, 0x042, 0x046],
	"绝": [0x088, 0x10e, 0x092, 0x1df, 0x115, 0x09f, 0x1d0, 0x011, 0x04f],
	"船": [0x08a, 0x1ca, 0x14a, 0x1d1, 0x140, 0x1df, 0x1d1, 0x151, 0x05f],
	"苇": [0x044, 0x1ff, 0x044, 0x010, 0x0fe, 0x010, 0x1ff, 0x011, 0x012],
	"荡": [0x044, 0x1ff, 0x044, 0x10f, 0x002, 0x09f, 0x015, 0x029, 0x153],
	"观": [0x1df, 0x051, 0x155, 0x155, 0x095, 0x08c, 0x14a, 0x14a, 0x013],
	"迹": [0x104, 0x01f, 0x14a, 0x00a, 0x05b, 0x04a, 0x192, 0x0c0, 0x11f],
	"钟": [0x084, 0x104, 0x19f, 0x095, 0x1d5, 0x09f, 0x1c4, 0x084, 0x0c4],
	"门": [0x080, 0x05f, 0x101, 0x101, 0x101, 0x101, 0x101, 0x101, 0x103],
	"闸": [0x09f, 0x041, 0x1fd, 0x155, 0x17d, 0x155, 0x17d, 0x111, 0x113],
	"阶": [0x1c4, 0x144, 0x18a, 0x191, 0x14a, 0x14a, 0x18a, 0x10a, 0x112],
	"雨": [0x1ff, 0x010, 0x1ff, 0x111, 0x199, 0x155, 0x199, 0x155, 0x103],
	"雾": [0x0fe, 0x1ff, 0x155, 0x078, 0x034, 0x0cb, 0x07c, 0x024, 0x0cc],
	"鬼": [0x020, 0x0fe, 0x092, 0x0fe, 0x092, 0x0fe, 0x024, 0x04a, 0x18f],
}


func _header_text(c: Control, font: Font, x: int, title: String, color: Color) -> void:
	# Keep the hand-hinted glyph grid intact. Scale only its draw transform.
	var anchor := Vector2(7 if x == 7 else PANEL_SIZE.x - 7, 8)
	c.draw_set_transform(anchor * 0.16, 0.0, Vector2.ONE * 0.84)
	for glyph in title:
		if HEADER_ROWS.has(glyph):
			var rows: Array = HEADER_ROWS[glyph]
			for y in HEADER_FONT_PX:
				for bit in HEADER_FONT_PX:
					if rows[y] & (256 >> bit):
						c.draw_rect(Rect2(x + bit, 4 + y, 1, 1), color)
		else:
			c.draw_string(font, Vector2(x, 12), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, HEADER_FONT_PX, color)
		x += HEADER_FONT_PX + 1
	c.draw_set_transform(Vector2.ZERO)


func _draw_map() -> void:
	if _canvas == null:
		return
	_rebuild_model()
	var c: Control = _canvas
	var hdr_h: float = HEADER_H if _is_grid_mode else HEADER_H_LINEAR
	c.draw_rect(Rect2(2.0, 2.0, PANEL_SIZE.x - 4.0, PANEL_SIZE.y - 4.0), COL_WASH)

	var font: Font = c.get_theme_default_font()
	if font != null:
		var ch_short: String = _chapter_short_name(GameState.current_chapter_id)
		var room_short: String = _room_short_name(GameState.current_room_id)
		var rw := room_short.length() * (HEADER_FONT_PX + 1) - 1
		_header_text(c, font, 7, ch_short, COL_TEXT_BRONZE)
		_header_text(c, font, int(PANEL_SIZE.x) - 7 - rw, room_short, COL_TEXT_PAPER)
	c.draw_line(Vector2(4.0, hdr_h), Vector2(PANEL_SIZE.x - 4.0, hdr_h), COL_DIVIDER, 0.6)

	for edge_v in _room_edges:
		var edge: Dictionary = edge_v as Dictionary
		if not edge.visited:
			continue
		var ra: Rect2 = edge["rect_a"] as Rect2
		var rb: Rect2 = edge["rect_b"] as Rect2
		var ca: Vector2 = ra.get_center()
		var cb: Vector2 = rb.get_center()
		var both_vis: bool = bool(edge.get("visited", false))
		var col: Color = COL_LINK_VISITED if both_vis else COL_LINK_DIM
		var lw: float = 1.0 if both_vis else 0.7
		if absf(ca.y - cb.y) < 1.5:
			var lx0: float = minf(ra.end.x, rb.end.x) + 0.5
			var lx1: float = maxf(ra.position.x, rb.position.x) - 0.5
			if lx1 > lx0:
				c.draw_line(Vector2(lx0, ca.y), Vector2(lx1, ca.y), col, lw)
		elif absf(ca.x - cb.x) < 1.5:
			var ly0: float = minf(ra.end.y, rb.end.y) + 0.5
			var ly1: float = maxf(ra.position.y, rb.position.y) - 0.5
			if ly1 > ly0:
				c.draw_line(Vector2(ca.x, ly0), Vector2(ca.x, ly1), col, lw)
		else:
			c.draw_line(ca, cb, col, lw)

	if _is_grid_mode:
		for line_v in _pair_lines:
			var line: Dictionary = line_v as Dictionary
			if not _nodes_by_room[line.a_room].visited or not _nodes_by_room[line.b_room].visited:
				continue
			_draw_dashed_segment(c, line.get("from", Vector2.ZERO) as Vector2, line.get("to", Vector2.ZERO) as Vector2, Color(COL_DASH_AMBER.r, COL_DASH_AMBER.g, COL_DASH_AMBER.b, 0.48), 0.7)

	for model_v in _node_models:
		if model_v.visited:
			_draw_room_node(c, model_v as Dictionary)

	for model_v in _node_models:
		var model: Dictionary = model_v as Dictionary
		if model.visited and bool(model.get("lamp_exists", false)):
			_draw_lamp_icon(c, model)

	if not _is_grid_mode:
		for line_v in _pair_lines:
			var line2: Dictionary = line_v as Dictionary
			if not _nodes_by_room[line2.a_room].visited or not _nodes_by_room[line2.b_room].visited:
				continue
			_draw_pair_link(c, line2.get("from", Vector2.ZERO) as Vector2, line2.get("to", Vector2.ZERO) as Vector2)
	for model_v in _node_models:
		var model2: Dictionary = model_v as Dictionary
		if not model2.visited:
			continue
		for wp_v in (model2.get("warps", []) as Array):
			_draw_warp_icon(c, wp_v as Dictionary)

	if not _player_marker.is_empty():
		_draw_player_marker(c)


func _draw_room_node(c: Control, model: Dictionary) -> void:
	var rect: Rect2 = model["rect"] as Rect2
	var visited: bool = bool(model.get("visited", false))
	var is_current: bool = bool(model.get("is_current", false))
	var sz_key: String = str(model.get("subzone", "main"))
	var sz_border: Color = SUBZONE_BORDERS.get(sz_key, COL_NODE_VISITED_BORDER) as Color
	if is_current:
		c.draw_rect(Rect2(rect.position - Vector2(1.0, 1.0), rect.size + Vector2(2.0, 2.0)), Color(COL_AMBER_HALO.r, COL_AMBER_HALO.g, COL_AMBER_HALO.b, 0.16 + 0.14 * _pulse))
		c.draw_rect(rect, COL_NODE_CURRENT_FILL)
		c.draw_rect(rect, COL_NODE_CURRENT_BORDER, false, 1.0)
	elif visited:
		c.draw_rect(rect, COL_NODE_VISITED_FILL)
		c.draw_rect(rect, sz_border if _is_grid_mode else COL_NODE_VISITED_BORDER, false, 1.0)
	else:
		c.draw_rect(rect, COL_NODE_UNVISITED_FILL)
		var unvis_col: Color = Color(sz_border.r, sz_border.g, sz_border.b, 0.42) if _is_grid_mode else COL_NODE_UNVISITED_BORDER
		_draw_dashed_rect_outline(c, rect, unvis_col)


func _draw_lamp_icon(c: Control, model: Dictionary) -> void:
	var pos: Vector2 = model.get("lamp_pos", Vector2.ZERO) as Vector2
	var unlocked: bool = bool(model.get("lamp_unlocked", false))
	var rad: float = 1.8 if _is_grid_mode else 2.6
	var inner: float = 0.85 if _is_grid_mode else 1.05
	if unlocked:
		c.draw_circle(pos, (2.6 if _is_grid_mode else 4.0) + 0.4 * _pulse, Color(COL_AMBER_HALO.r, COL_AMBER_HALO.g, COL_AMBER_HALO.b, 0.18 + 0.12 * _pulse))
		_draw_diamond(c, pos, rad, COL_AMBER, true)
		_draw_diamond(c, pos, inner, COL_AMBER_BRIGHT, true)
	else:
		_draw_diamond(c, pos, rad, COL_GREY_LOCK, true)
		_draw_diamond(c, pos, inner, COL_GREY_LOCK_INK, true)


func _draw_warp_icon(c: Control, wp: Dictionary) -> void:
	var pos: Vector2 = wp.get("pos", Vector2.ZERO) as Vector2
	var unlocked: bool = bool(wp.get("unlocked", false))
	if _is_grid_mode:
		if unlocked:
			_draw_diamond(c, pos, 1.6, COL_AMBER, true)
			_draw_diamond(c, pos, 0.7, COL_AMBER_BRIGHT, true)
		else:
			c.draw_rect(Rect2(pos.x - 1.1, pos.y - 1.1, 2.2, 2.2), COL_GREY_LOCK)
		return
	if unlocked:
		c.draw_circle(pos, 4.2 + 0.5 * _pulse, Color(COL_AMBER_HALO.r, COL_AMBER_HALO.g, COL_AMBER_HALO.b, 0.16 + 0.12 * _pulse))
		_draw_diamond(c, pos, 2.8, COL_AMBER, true)
		_draw_diamond(c, pos, 1.15, COL_AMBER_BRIGHT, true)
	else:
		var body: Rect2 = Rect2(pos.x - 2.0, pos.y - 0.4, 4.0, 3.3)
		c.draw_rect(body, COL_GREY_LOCK)
		c.draw_rect(body, COL_GREY_LOCK_INK, false, 0.5)
		var pts: PackedVector2Array = PackedVector2Array()
		for k in range(7):
			var ang: float = PI + float(k) / 6.0 * PI
			pts.append(pos + Vector2(cos(ang) * 1.75, -0.4 + sin(ang) * 1.75))
		c.draw_polyline(pts, COL_GREY_LOCK, 0.9)


func _draw_dashed_segment(c: Control, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var dist: float = a.distance_to(b)
	if dist < 1.0:
		return
	var dir: Vector2 = (b - a) / dist
	var d: float = 0.0
	while d < dist:
		var de: float = minf(d + 2.0, dist)
		c.draw_line(a + dir * d, a + dir * de, color, width)
		d += 3.8


func _draw_pair_link(c: Control, a: Vector2, b: Vector2) -> void:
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
	var r_halo: float = 2.4 if _is_grid_mode else 3.2
	var r_dot: float = 1.2 if _is_grid_mode else 1.45
	c.draw_circle(pos, r_halo, Color(COL_AMBER_HALO.r, COL_AMBER_HALO.g, COL_AMBER_HALO.b, 0.26 + 0.20 * _pulse))
	c.draw_circle(pos, r_dot, COL_PLAYER)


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
	var dash: float = 1.6 if _is_grid_mode else 1.8
	var step: float = 3.2 if _is_grid_mode else 3.6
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


func get_minimap_rect() -> Rect2:
	var p: Vector2 = global_position if is_inside_tree() else position
	return Rect2(p, PANEL_SIZE)


func get_room_nodes() -> Array[Dictionary]:
	_rebuild_model()
	return _node_models.duplicate(true)


func get_room_edges() -> Array[Dictionary]:
	_rebuild_model()
	return _room_edges.duplicate(true)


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
				return str(wp.get("state", "none"))
	return "none"


func get_current_room_highlight() -> String:
	_rebuild_model()
	for model_v in _node_models:
		var model: Dictionary = model_v as Dictionary
		if bool(model.get("is_current", false)):
			return str(model.get("room_id", ""))
	return ""


func get_subzone_counts() -> Dictionary:
	_rebuild_model()
	var counts: Dictionary = {}
	for model_v in _node_models:
		var sz: String = str((model_v as Dictionary).get("subzone", "main"))
		counts[sz] = int(counts.get(sz, 0)) + 1
	return counts


func is_hidden_for_ui() -> bool:
	return _hidden_for_ui or not visible


func is_hidden_by_ui() -> bool:
	return is_hidden_for_ui()
