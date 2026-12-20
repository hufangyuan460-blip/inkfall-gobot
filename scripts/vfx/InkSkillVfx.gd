extends Node2D
class_name InkSkillVfx
## 《墨劫》主动招式通用水墨演出特效（按 behavior_type 驱动，支持后续章节直接换色复用）：
## - shockwave_slam：玄墨断岳地面冲击波 + 墨岩尖刺；
## - dash_flurry：飞白逐影三段疾斩残光；
## - ward_shield：琥珀引魂护心灯暖金光环；
## - execute_verdict：朱砂绝墨终裁十字斩 + 印环。

var _behavior: String = "shockwave_slam"
var _dir: int = 1
var _duration: float = 0.34
var _elapsed: float = 0.0
var _col_main: Color = Color(0.84, 0.63, 0.30, 1.0)
var _col_accent: Color = Color(0.98, 0.90, 0.72, 1.0)


func setup(behavior_type: String, facing: int, color_hex: String, accent_hex: String) -> void:
	_behavior = behavior_type
	_dir = 1 if facing >= 0 else -1
	_col_main = Color.from_string(color_hex, Color(0.84, 0.63, 0.30))
	_col_accent = Color.from_string(accent_hex, Color(0.98, 0.90, 0.72))
	_duration = 0.45 if behavior_type == "ward_shield" else (0.38 if behavior_type == "execute_verdict" else 0.34)
	z_index = 17
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var fade: float = 1.0 - pow(t, 1.4)
	var d: float = float(_dir)

	match _behavior:
		"shockwave_slam":
			# 玄墨断岳：向前推进的墨石尖刺与金边冲击波
			var reach: float = lerpf(24.0, 108.0, pow(t, 0.55))
			draw_line(Vector2(0.0, -2.0), Vector2(d * reach, -2.0), Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.92 * fade), 3.0)
			for i in range(4):
				var sx: float = d * (18.0 + float(i) * 24.0)
				var h: float = (28.0 - float(i) * 3.5) * sin(clampf(t * 2.2 - float(i) * 0.14, 0.0, 1.0) * PI)
				if h > 1.0:
					var spike: PackedVector2Array = PackedVector2Array([
						Vector2(sx - 7.0, 0.0),
						Vector2(sx + d * 4.0, -h),
						Vector2(sx + 7.0, 0.0),
					])
					draw_colored_polygon(spike, Color(0.06, 0.08, 0.10, 0.90 * fade))
					draw_polyline(spike, Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.88 * fade), 1.4)

		"dash_flurry":
			# 飞白逐影：三道错落高速斜斩残芒
			for i in range(3):
				var ox: float = d * (float(i) * 28.0)
				var oy: float = -22.0 + float(i % 2) * 8.0
				var p1: Vector2 = Vector2(ox - d * 18.0, oy - 16.0)
				var p2: Vector2 = Vector2(ox + d * 24.0, oy + 14.0)
				draw_line(p1, p2, Color(_col_main.r, _col_main.g, _col_main.b, 0.85 * fade), 3.2)
				draw_line(p1 + Vector2(0.0, 2.0), p2 - Vector2(0.0, 2.0), Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.95 * fade), 1.4)

		"ward_shield":
			# 琥珀引魂护心灯：温暖扩散护盾环
			var rad: float = lerpf(12.0, 38.0, pow(t, 0.6))
			draw_circle(Vector2(0.0, -24.0), rad, Color(_col_main.r, _col_main.g, _col_main.b, 0.20 * fade))
			draw_arc(Vector2(0.0, -24.0), rad, 0.0, TAU, 36, Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.92 * fade), 2.0)
			draw_arc(Vector2(0.0, -24.0), rad * 0.72, 0.0, TAU, 28, Color(_col_main.r, _col_main.g, _col_main.b, 0.72 * fade), 1.2)

		"execute_verdict":
			# 朱砂绝墨终裁：巨大朱砂金十字裂斩 + 印环
			var center: Vector2 = Vector2(d * 48.0, -26.0)
			var span: float = lerpf(16.0, 48.0, pow(t, 0.45))
			draw_circle(center, span * 0.55, Color(_col_main.r, _col_main.g, _col_main.b, 0.22 * fade))
			draw_arc(center, span * 0.72, 0.0, TAU, 32, Color(_col_main.r, _col_main.g, _col_main.b, 0.85 * fade), 2.0)
			draw_line(center + Vector2(-span, -span * 0.65), center + Vector2(span, span * 0.65), Color(0.08, 0.04, 0.05, 0.90 * fade), 6.0)
			draw_line(center + Vector2(-span, -span * 0.65), center + Vector2(span, span * 0.65), Color(_col_main.r, _col_main.g, _col_main.b, 0.96 * fade), 3.4)
			draw_line(center + Vector2(-span, -span * 0.65), center + Vector2(span, span * 0.65), Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.98 * fade), 1.4)
			draw_line(center + Vector2(-span * 0.85, span * 0.65), center + Vector2(span * 0.85, -span * 0.65), Color(_col_main.r, _col_main.g, _col_main.b, 0.94 * fade), 3.0)
			draw_line(center + Vector2(-span * 0.85, span * 0.65), center + Vector2(span * 0.85, -span * 0.65), Color(_col_accent.r, _col_accent.g, _col_accent.b, 0.98 * fade), 1.2)
