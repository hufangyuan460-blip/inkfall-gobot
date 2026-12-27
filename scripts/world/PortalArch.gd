extends Node2D
## T-044: Data-driven 3D ink-stone arch for the RoomExitPortal family.
## Shares the BellPassage visual language (stone voussoirs, deep mist, steps, lanterns, moss, base shadow)
## while deriving direction, mirror, lighting and sealed state from portal data only.
## Drawn once in the 2x grid (rendered at scale 0.5); RoomExitPortal draws animated embers and the direction cue.

signal state_changed(open_now: bool, direction: String)

const DIRECTIONS: Array[String] = ["up", "down", "left", "right", "secret"]

var direction: String = "up"
var open_now: bool = true
var seal_kind: String = "rune"
var _mirror: bool = false


func configure(dir: String, open_state: bool, seal_style: String = "rune") -> void:
	direction = dir if DIRECTIONS.has(dir) else "up"
	open_now = open_state
	seal_kind = seal_style if not seal_style.is_empty() else "rune"
	_mirror = direction == "left"
	queue_redraw()


func set_open(open_state: bool) -> void:
	if open_now == open_state:
		return
	open_now = open_state
	queue_redraw()
	state_changed.emit(open_now, direction)


func set_seal_style(seal_style: String) -> void:
	if seal_kind == seal_style:
		return
	seal_kind = seal_style
	queue_redraw()


func is_mirrored() -> bool:
	return _mirror


func arrow_vector() -> Vector2:
	match direction:
		"down":
			return Vector2(0.0, 1.0)
		"left":
			return Vector2(-1.0, 0.0)
		"right":
			return Vector2(1.0, 0.0)
		_:
			return Vector2(0.0, -1.0)


func get_visual_signature() -> Dictionary:
	var is_side: bool = direction == "left" or direction == "right"
	var is_secret: bool = direction == "secret"
	var is_down: bool = direction == "down"
	var inner_r: int = 25 if is_secret else 29
	var outer_r: int = 42 if is_secret else 47
	return {
		"kind": "PortalArch",
		"direction": direction,
		"open": open_now,
		"mirrored": _mirror,
		"seal_kind": seal_kind,
		"arrow": arrow_vector(),
		"side_corridor": is_side,
		"stairs": ("down" if is_down else "up"),
		"inner_radius": inner_r,
		"outer_radius": outer_r,
		"layers": ["far_mist", "depth_path", "arch_ring", "pillars", "lanterns", "base_shadow"],
		"has_arch_ring": true,
		"has_depth_steps": true,
		"has_lanterns": true,
		"warm_lit": open_now,
		"sealed": not open_now,
		"span": Vector2(-60.0, 60.0),
		"top_y": -124.0,
	}


func block(x: int, y: int, w: int, h: int, color: Color) -> void:
	if _mirror:
		draw_rect(Rect2(-x - w, y, w, h), color)
	else:
		draw_rect(Rect2(x, y, w, h), color)


func _rect(x: int, y: int, w: int, h: int, color: Color) -> void:
	block(x, y, w, h, color)


func _draw() -> void:
	var is_side: bool = direction == "left" or direction == "right"
	var is_secret: bool = direction == "secret"
	var is_down: bool = direction == "down"
	var inner_r: int = 25 if is_secret else 29
	var outer_r: int = 42 if is_secret else 47
	var arch_cy: int = -72
	var ink: Color = Color("151f25")
	var stone_side_l: Color = Color("344851")
	var stone_side_r: Color = Color("43565d")
	var stone_dark: Color = Color("223136")
	var stone_mid: Color = Color("38444a")
	var stone_light: Color = Color("6b736d")
	var seal_water: bool = seal_kind == "water"
	var seal_wall: bool = seal_kind == "wall"
	var open_col := open_now

	# ---- 1) Outer buttress / buried wall silhouette (back layer, depth) ----
	for side in [-1, 1]:
		var wall_side: Color = stone_side_r if side == 1 else stone_side_l
		var top_h := 0
		for i in range(13):
			var x: int = (outer_r + 1 + i * 2) * side
			top_h = -98 + int(i * 4.2) + int(round(sin(i * 0.77 + side) * 5))
			top_h = clampi(top_h, -104, -34)
			block(x, top_h, 2, -top_h - 6, wall_side.darkened(0.18 if i % 2 else 0.05))
			if i % 3 == 0:
				block(x, top_h, 2 if side == 1 else 1, 2, stone_light.darkened(0.25))
		# dark vertical joints in the buttress
		for j in range(4):
			var jx: int = (outer_r + 8 + j * 6) * side
			if side < 0:
				jx += 4
			block(jx, -86 + j * 7, 1, 58 - j * 7, Color(0.055, 0.10, 0.13, 0.42))

	# ---- 2) Interior depth: mist, distant silhouette, stairs or side corridor ----
	for y in range(-103, -2):
		var half: int = inner_r if y >= arch_cy else int(floor(sqrt(max(0.0, float(inner_r * inner_r - (y - arch_cy) * (y - arch_cy))))))
		if half <= 0:
			continue
		var t: float = clampf((float(y) + 103.0) / 92.0, 0.0, 1.0)
		var mist: Color
		if open_col:
			mist = Color("111b23").lerp(Color("7b9a99"), 0.10 + 0.62 * t * t)
			if is_secret:
				mist = Color("0f1c20").lerp(Color("5f8f88"), 0.10 + 0.58 * t * t)
			elif is_down:
				mist = Color("0d161d").lerp(Color("4f6f78"), 0.08 + 0.42 * t * t)
		else:
			mist = Color("101820").lerp(Color("33464f"), 0.10 + 0.36 * t * t)
		block(-half, y, half * 2, 1, mist)

	if open_col:
		# distant mist silhouettes (bell tower / cavern wall / teal ruin)
		for sy in range(-96, -52):
			var hw: int = 0
			if sy < arch_cy:
				hw = int(floor(sqrt(max(0.0, float(inner_r * inner_r - (sy - arch_cy) * (sy - arch_cy))))))
			else:
				hw = inner_r
			if hw < 4:
				continue
			var sil_col: Color = Color("31464c") if not is_secret else Color("27454a")
			if is_side:
				# corridor vertical frames receding to the canonical right
				for k in range(5):
					var fx: int = -inner_r + 4 + k * 10 - sy / 14
					if absf(float(fx)) <= float(hw - 2) and k >= 2:
						block(fx, sy, 2 if k < 4 else 1, 1, sil_col.lightened(0.04 * k))
			elif is_down:
				if absf(sy + 80) < 8 and absf(hw - 8) < 12:
					block(-hw + 3, sy, 3, 1, sil_col)
					block(hw - 6, sy, 3, 1, sil_col)
			else:
				# small distant watchtower tier silhouette, echoing the BellPassage far tower
				var tw: int = 3 + int(floor((sy + 96) / 11.0))
				if sy >= -94 and sy <= -64:
					var top_c: int = 4 if not is_secret else -4
					block(top_c - tw, sy, tw * 2, 1, sil_col if sy % 5 != 0 else sil_col.lightened(0.10))
					if sy >= -82 and sy <= -74:
						block(top_c - 1, sy, 3, 1, Color("9fb9a9") if not is_secret else Color("7cb7bc"))

		if is_side:
			_draw_side_corridor(inner_r, arch_cy, is_secret)
		elif is_down:
			_draw_down_stairs(inner_r)
		else:
			_draw_up_stairs(is_secret)
		# depth glow band near doorway centre
		var glow_col: Color = Color(0.72, 0.86, 0.82, 0.10) if not is_secret else Color(0.48, 0.76, 0.72, 0.12)
		block(-inner_r + 4, -64, (inner_r - 4) * 2, 5, glow_col)

	# ---- 3) Stone arch ring (voussoirs) ----
	_draw_arch_ring(arch_cy, inner_r, outer_r, ink, open_col)

	# ---- 4) Pillars / jambs with block courses and plinths ----
	_draw_pillars(arch_cy, outer_r, ink, open_col, is_secret)

	# ---- 5) Interior fill when sealed OR decorative inner shadow lip ----
	if not open_col:
		_draw_seal_slab(arch_cy, inner_r, ink, stone_dark, seal_water, seal_wall)
		# retract ring shadow on top of slab edge
		for side in [-1, 1]:
			block((side * inner_r) - (1 if side == 1 else 0), arch_cy - 6, 2, 70, Color(0.05, 0.08, 0.10, 0.55))
	else:
		# inner rim light lip on the opening
		for dy in range(-inner_r, 0):
			for x in range(-inner_r, inner_r + 1):
				var r: float = sqrt(float(x * x + dy * dy))
				if r > float(inner_r) or r < float(inner_r - 2):
					continue
				var rim: Color = Color("ad9060") if x >= 0 else Color("1b262d")
				block(x, dy + arch_cy, 1, 1, Color(rim.r, rim.g, rim.b, 0.55 if x >= 0 else 0.8))

	# ---- 6) Lanterns (or unlit fittings) + door bells ----
	_draw_lanterns(arch_cy, outer_r, open_col, ink, is_secret)

	# ---- 7) Moss strands, cracks, rubble and grounded base ----
	_draw_moss_and_cracks(arch_cy, inner_r, outer_r, open_col, is_secret)
	block(-38, -6, 76, 6, ink)
	if not open_col:
		block(-38, -6, 76, 2, Color("4e5b60"))
		block(-30, -6, 60, 2, Color("3c4a50"))
	else:
		block(-38, -6, 76, 2, Color("818078"))
		block(-30, -6, 60, 2, Color("9a927a"))
	block(-42, -2, 84, 2, Color(0.04, 0.06, 0.08, 0.72))
	if open_col:
		# low warm pool under lanterns at the plinth
		for side in [-1, 1]:
			block((outer_r + 4) * side, -7, 6 if side > 0 else 6, 1, Color(0.78, 0.60, 0.34, 0.35))


func _draw_up_stairs(is_secret: bool) -> void:
	var inner_max: int = 18 if is_secret else 27
	var y0: int = -4
	for i in range(11):
		var width: int = mini(inner_max, 30 - i * 2 if not is_secret else 26 - i * 2)
		var rise: int = 6 - i / 3
		var center: int = i / 2
		var y1: int = y0 - rise
		var stone: Color = Color("223136").lerp(Color("748b8c"), i * 0.07)
		if is_secret:
			stone = Color("1b2b2e").lerp(Color("5d8f88"), i * 0.07)
		block(center - width, y1, width * 2, rise + 1, stone)
		block(center - width, y1, width * 2, 1, stone.lightened(0.26))
		block(center - width, y0, width * 2, 1, stone.lightened(0.06))
		block(center + (3 if i % 2 else -6), y1, 1, rise + 1, stone.darkened(0.24))
		y0 = y1


func _draw_down_stairs(inner_max: int) -> void:
	var y_top: int = -62
	for i in range(11):
		var width: int = 9 + i * 2
		if width > inner_max:
			width = inner_max
		var rise: int = 4 + i / 4
		var y1: int = y_top + rise
		var col: Color = Color("7b9292").lerp(Color("182229"), clampf(float(i) / 9.0, 0.0, 1.0))
		# descending steps: lit tread at top of each step, deep riser below
		block(-width, y_top, width * 2, rise, col)
		block(-width, y_top, width * 2, 1, col.lightened(0.30))
		block(-width, y1 - 1, width * 2, 1, col.darkened(0.38))
		block((i % 2) * 2 - 1, y_top, 1, rise, col.darkened(0.28))
		y_top = y1
	# dark well mouth at the bottom
	block(-min(inner_max, 18), max(y_top, -12), min(inner_max, 18) * 2, 6, Color("0d151c"))


func _draw_side_corridor(inner_r: int, arch_cy: int, is_secret: bool) -> void:
	# Receding rectangular doorway frames toward canonical +x (mirrored for left exits).
	for k in range(6):
		var fx0: int = -inner_r + 3 + k * 8
		var fx1: int = inner_r - 4 - k * 2
		if fx0 >= fx1:
			break
		var top_y: int = -84 + k * 5
		var bottom_y: int = -6 - k
		var frame_col: Color = Color("1c2c34") if not is_secret else Color("16272b")
		frame_col = frame_col.lightened(0.07 * k)
		block(fx0, top_y, 2, bottom_y - top_y, frame_col)
		block(fx0, top_y, fx1 - fx0, 2, frame_col)
		block(fx0, bottom_y - 2, fx1 - fx0, 2, frame_col)
		if k >= 3:
			# far destination slit of pale mist
			var slit_col: Color = Color(0.58, 0.76, 0.74, 0.30 + 0.05 * k)
			block(fx0 + 3, top_y + 4, maxi(1, fx1 - fx0 - 6), maxi(1, bottom_y - top_y - 8), slit_col)
	# side steps receding to the right: lit treads and shallow risers
	for k in range(8):
		var sx: int = -inner_r + 5 + k * 6
		var sy: int = -8 - k * 2
		var step_col: Color = Color("2b3f45").lerp(Color("7b9592"), k * 0.09)
		block(sx, sy, 20 - k, 4, step_col)
		block(sx, sy, 20 - k, 1, step_col.lightened(0.24))
		block(sx, sy + 3, 20 - k, 1, step_col.darkened(0.28))
	# right-hand depth glow column (toward exit direction)
	var glow: Color = Color(0.78, 0.86, 0.74, 0.16) if not is_secret else Color(0.46, 0.72, 0.68, 0.18)
	block(inner_r - 12, -78, 9, 58, glow)


func _draw_arch_ring(arch_cy: int, inner_r: int, outer_r: int, ink: Color, open_col: bool) -> void:
	for dy in range(-outer_r - 1, 2):
		for x in range(-outer_r - 1, outer_r + 2):
			var radius: float = sqrt(float(x * x + dy * dy))
			if radius > float(outer_r) or radius < float(inner_r):
				continue
			var angle: float = atan2(float(dy), float(x)) + PI
			var joint: float = fposmod(angle * 15.0 / PI, 1.0)
			var col: Color = Color("445057").lightened(0.06 * sin(floor(angle * 15.0 / PI) * 14.7))
			if not open_col:
				col = Color("333f47").lightened(0.05 * sin(floor(angle * 15.0 / PI) * 14.7))
			if radius < float(inner_r + 5):
				col = Color("172229") if x < 0 else (Color("29333a") if open_col else Color("232e35"))
			if radius > float(outer_r - 1) or radius < float(inner_r + 1) or joint < 0.075:
				col = ink
			elif radius > float(outer_r - 3):
				col = Color("78817d") if open_col else Color("566269")
			elif radius > float(outer_r - 4):
				col = Color("333d40")
			elif radius < float(inner_r + 6) and radius >= float(inner_r + 5):
				if open_col:
					col = Color("ad9060") if not _mirror else Color("9c8258")
				else:
					col = Color("4b5b63")
			elif joint > 0.90:
				col = col.lightened(0.13)
			block(x, dy + arch_cy, 1, 1, col)
	# keystone crest at top of arch
	var crest: Color = Color("6b736d") if open_col else Color("44545c")
	block(-6, arch_cy - outer_r - 2, 12, 6, ink)
	block(-5, arch_cy - outer_r - 1, 10, 4, crest)
	block(-3, arch_cy - outer_r, 6, 1, crest.lightened(0.25))
	if open_col:
		block(-1, arch_cy - outer_r, 2, 2, Color("cbaa66") if not (direction == "secret") else Color("7cb7bc"))
	else:
		block(-1, arch_cy - outer_r + 1, 2, 1, Color("8fa4ad"))


func _draw_pillars(arch_cy: int, outer_r: int, ink: Color, open_col: bool, is_secret: bool) -> void:
	var center_off: int = 34 if not is_secret else 32
	for side in [-1, 1]:
		var center: int = side * center_off
		block(center - 11, arch_cy, 23, 68, ink)
		for i in range(6):
			var top: int = arch_cy + 2 + i * 11
			var block_col: Color = Color("38444a") if open_col else Color("2a363d")
			if i % 2 == 1:
				block_col = block_col.darkened(0.06)
			block(center - 9, top, 19, 10, block_col)
			block(center - 8, top, 13, 1, Color("657478") if open_col else Color("4b5b63"))
			block(center - 8, top + 1, 2, 8, Color("515b5a") if open_col else Color("3d4a51"))
			block(center + 5, top + 1, 4, 9, Color("243139"))
			block(center - 1, top, 1, 10, Color("76694e") if open_col else Color("4a5459"))
			block(center + 1, top, 1, 10, Color("232d33"))
			block(center - 9 * side - 1, top, 3, 10, Color("1a272f"))
		# cap and base plinth
		for top in [arch_cy - 9, arch_cy + 62]:
			block(center - 13, top, 27, 11, ink)
			block(center - 12, top + 1, 25, 3, Color("6b736d") if open_col else Color("495860"))
			block(center - 10, top + 5, 21, 4, Color("404b50") if open_col else Color("313e45"))
			block(center - 9, top + 5, 19, 1, Color("a28453") if open_col else Color("5c6a70"))
			block(center - 13, top, 18, 1, Color("7d8058") if open_col else Color("4b585e"))


func _draw_seal_slab(arch_cy: int, inner_r: int, ink: Color, stone_dark: Color, seal_water: bool, seal_wall: bool) -> void:
	# solid sealed stone slab covering the whole opening (no stairs / no depth path visible)
	for y in range(arch_cy - inner_r - 2, -3):
		var half: int
		if y < arch_cy:
			half = int(floor(sqrt(max(0.0, float(inner_r * inner_r - (y - arch_cy) * (y - arch_cy))))))
		else:
			half = inner_r
		if half <= 1:
			continue
		var t: float = clampf((float(y) + 100.0) / 94.0, 0.0, 1.0)
		var slab: Color = Color("1d2a31").lerp(Color("3f525a"), 0.20 + 0.45 * t)
		block(-half, y, half * 2, 1, slab)
	# large stone slab joints
	for row in range(6):
		var yy: int = arch_cy - 24 + row * 12
		var hw: int = inner_r if yy >= arch_cy else int(floor(sqrt(max(0.0, float(inner_r * inner_r - (yy - arch_cy) * (yy - arch_cy))))))
		if hw <= 3:
			continue
		block(-hw + 1, yy, maxi(1, hw * 2 - 2), 1, ink.lightened(0.06))
		var jx: int = (-hw + 2) + (row % 3) * 11
		block(jx, yy, 1, 10, Color(0.03, 0.06, 0.08, 0.55))
	# slab edge inner shadow
	for side in [-1, 1]:
		block((side * inner_r) - (1 if side == 1 else 0), arch_cy - 18, 2, 82, Color(0.05, 0.08, 0.10, 0.60))

	if seal_water:
		# ink-water sluice seal: cool water lines + droplets + central lock
		for i in range(5):
			var yy2: int = -58 + i * 10
			for x in range(-inner_r + 4, inner_r - 4):
				var wave: int = roundi(sin(x * 0.32 + i * 1.4) * 2.0)
				if x % 3 != 0:
					continue
				block(x, yy2 + wave, 2, 1, Color("5f9199") if i < 2 else Color("4b7a84"))
		for i in range(7):
			var dx: int = -18 + i * 6
			block(dx, -74 + (i % 3) * 5, 1, 3, Color("7cb7bc"))
		block(-9, -52, 18, 26, ink)
		block(-7, -50, 14, 22, Color("38505a"))
		block(-5, -47, 10, 2, Color("78a9ac"))
		block(-5, -40, 10, 2, Color("78a9ac"))
		block(-4, -32, 8, 1, Color("5f9199"))
		block(-1, -44, 2, 12, Color("cbaa66"))
	elif seal_wall:
		# cracked wall seal: jagged dark fissures and loose stones
		var crack_a: Array[Vector2i] = [Vector2i(-18, -82), Vector2i(-11, -72), Vector2i(-14, -62), Vector2i(-4, -50), Vector2i(-8, -36), Vector2i(1, -26), Vector2i(-3, -14)]
		for i in range(crack_a.size() - 1):
			var a: Vector2i = crack_a[i]
			var b: Vector2i = crack_a[i + 1]
			var steps: int = maxi(abs(b.x - a.x), abs(b.y - a.y))
			for s in range(steps + 1):
				var px: int = roundi(lerpf(float(a.x), float(b.x), float(s) / float(maxi(1, steps))))
				var py: int = roundi(lerpf(float(a.y), float(b.y), float(s) / float(maxi(1, steps))))
				block(px, py, 2, 2, ink)
				if s % 3 == 0:
					block(px + 2, py + 1, 2, 1, Color("5a6a6e"))
		for i in range(5):
			block(-20 + i * 9, -34 + (i % 2) * 9, 5, 4, Color("3b4c53"))
			block(-20 + i * 9, -34 + (i % 2) * 9, 5, 1, Color("64777b"))
		block(-8, -58, 16, 22, ink)
		block(-6, -56, 12, 18, Color("3a4b52"))
		block(-4, -52, 8, 2, Color("9fb3b6"))
		block(-4, -44, 8, 2, Color("9fb3b6"))
		block(-1, -58, 2, 22, Color("6d7f82"))
	else:
		# generic rune seal ring
		for ang in range(0, 360, 8):
			var rad: float = deg_to_rad(float(ang))
			var r: int = 13
			block(roundi(cos(rad) * r), -42 + roundi(sin(rad) * r), 2, 2, Color("7f9aa2"))
			if ang % 24 == 0:
				block(roundi(cos(rad) * (r + 4)), -42 + roundi(sin(rad) * (r + 4)), 1, 1, Color("a9bcc2"))
		block(-2, -44, 4, 14, Color("c2d1d2"))
		block(-8, -43, 16, 2, Color("8fa4aa"))
		block(-8, -36, 16, 2, Color("8fa4aa"))


func _draw_lanterns(arch_cy: int, outer_r: int, open_col: bool, ink: Color, is_secret: bool) -> void:
	var lx: int = outer_r - 4 if not is_secret else outer_r - 3
	if lx < 30:
		lx = 30
	for side in [-1, 1]:
		var x: int = side * (lx + 8)
		# bracket arm from pillar
		block(min(x - side * 8, x + 1), arch_cy - 4, 9, 2, Color("3b3026") if open_col else Color("28333a"))
		block(x - 1, arch_cy - 2, 2, 4, Color("4f4131") if open_col else Color("2c3940"))
		# chain
		block(x - 1, arch_cy + 1, 2, 8, Color("524436") if open_col else Color("2d3a41"))
		# lantern cap and frame
		block(x - 6, arch_cy + 8, 13, 2, ink)
		block(x - 5, arch_cy + 9, 11, 2, Color("6b5334") if open_col else Color("39464d"))
		block(x - 6, arch_cy + 11, 13, 14, ink)
		block(x - 4, arch_cy + 12, 9, 12, Color("3a3126") if open_col else Color("232f36"))
		# paper pane / core
		if open_col:
			block(x - 3, arch_cy + 13, 7, 10, Color("8a6337"))
			block(x - 2, arch_cy + 14, 5, 8, Color("d79a4d"))
			block(x - 1, arch_cy + 15, 3, 6, Color("ffe3a3"))
			block(x - 1, arch_cy + 16, 1, 2, Color("fff4cf"))
		else:
			block(x - 3, arch_cy + 13, 7, 10, Color("1c282f"))
			block(x - 2, arch_cy + 14, 5, 8, Color("26343c"))
		# bottom finial
		block(x - 3, arch_cy + 25, 7, 2, ink)
		block(x - 1, arch_cy + 27, 3, 3, Color("6b5334") if open_col else Color("39464d"))
		if open_col:
			block(x - 2, arch_cy + 30, 5, 1, Color("cbaa66"))
		else:
			block(x - 2, arch_cy + 30, 5, 1, Color("4e5c63"))


func _draw_moss_and_cracks(arch_cy: int, inner_r: int, outer_r: int, open_col: bool, is_secret: bool) -> void:
	# moss draping from joints / plinth, slightly asymmetric so left/right mirror stays exact
	var moss_dark: Color = Color("343f38") if not is_secret else Color("2a3b36")
	var moss_mid: Color = Color("596348") if not is_secret else Color("48695b")
	var moss_tip: Color = Color("919066") if not is_secret else Color("7cae95")
	for side in [-1, 1]:
		var roots: Array[Vector2i] = [
			Vector2i((outer_r - 4) * side, arch_cy - 6),
			Vector2i((inner_r + 3) * side, arch_cy + 56),
			Vector2i((outer_r - 8) * side, arch_cy - 12),
		]
		for root_i in range(roots.size()):
			var root: Vector2i = roots[root_i]
			for i in range(11):
				var depth: int = roundi(2 + 2 * sin(i * 0.65 + root.y) + cos(i * 1.87 + root_i))
				var x0: int = root.x + i * side
				var y0: int = root.y
				if depth > 0:
					block(x0, y0 - 1, 1, depth + 1, moss_dark)
					block(x0, y0 - 1, 1, maxi(1, depth / 2), moss_mid)
				if depth >= 4:
					block(x0, y0 - 2, 1, 1, moss_tip)
		# small moss tufts along base
		for i in range(3):
			var bx: int = (22 + i * 4) * side
			block(bx, -6 - (i % 2), 2, 1 + i % 2, moss_mid)
	if not open_col:
		return
	# weathered cracks in the ring/pillars
	for i in range(5):
		var cx: int = (inner_r + 8) * (1 if i % 2 == 0 else -1) + i
		var cy: int = arch_cy + 12 + i * 8
		block(cx, cy, 1, 2, Color(0.05, 0.08, 0.10, 0.65))
		block(cx + (1 if i % 2 == 0 else -1), cy + 2, 1, 2, Color(0.05, 0.08, 0.10, 0.55))
	if is_secret:
		# teal rune notches in the rock wall
		for i in range(4):
			block(-22 + i * 13, arch_cy - outer_r + 12 + (i % 2) * 4, 2, 2, Color("478c83"))
			block(-21 + i * 13, arch_cy - outer_r + 14 + (i % 2) * 4, 1, 1, Color("7cb7bc"))
