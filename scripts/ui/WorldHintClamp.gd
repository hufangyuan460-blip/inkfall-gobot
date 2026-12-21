extends RefCounted
class_name WorldHintClamp
## 世界→HUD 交互提示框屏幕边界 Clamp（480×270 逻辑视口，留 4px 边距）。
## 解决靠屏幕左/右边缘的 NPC / 告示 / 石中剑 / 裂墙 / 引魂灯等提示框被裁切的问题。

const VIEWPORT_SIZE: Vector2 = Vector2(480.0, 270.0)
const MARGIN: float = 4.0


static func clamp_top_left(desired: Vector2, size: Vector2, viewport: Vector2 = VIEWPORT_SIZE, margin: float = MARGIN) -> Vector2:
	var max_x: float = maxf(margin, viewport.x - margin - maxf(0.0, size.x))
	var max_y: float = maxf(margin, viewport.y - margin - maxf(0.0, size.y))
	return Vector2(clampf(desired.x, margin, max_x), clampf(desired.y, margin, max_y))


static func measure(hint: Control) -> Vector2:
	if hint == null:
		return Vector2.ZERO
	var sz: Vector2 = hint.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = hint.get_combined_minimum_size()
	if sz.x <= 1.0 or sz.y <= 1.0:
		# PanelContainer min size can be stale before first layout; fall back to children bounds.
		sz = hint.get_minimum_size()
	return sz


static func apply(hint: Control, owner_node: Node2D, base_offset: Vector2, margin: float = MARGIN) -> Vector2:
	if hint == null or owner_node == null or not is_instance_valid(owner_node):
		return base_offset
	var vp: Viewport = owner_node.get_viewport()
	if vp == null:
		hint.position = base_offset
		return base_offset
	var canvas_xf: Transform2D = vp.get_canvas_transform()
	var owner_screen: Vector2 = canvas_xf * owner_node.global_position
	var desired_screen: Vector2 = owner_screen + base_offset
	var sz: Vector2 = measure(hint)
	var clamped_screen: Vector2 = clamp_top_left(desired_screen, sz, VIEWPORT_SIZE, margin)
	var local_pos: Vector2 = clamped_screen - owner_screen
	hint.position = local_pos
	return local_pos


static func screen_rect(hint: Control, owner_node: Node2D) -> Rect2:
	if hint == null or owner_node == null or not is_instance_valid(owner_node):
		return Rect2()
	var vp: Viewport = owner_node.get_viewport()
	var canvas_xf: Transform2D = vp.get_canvas_transform() if vp != null else Transform2D.IDENTITY
	var owner_screen: Vector2 = canvas_xf * owner_node.global_position
	var sz: Vector2 = measure(hint)
	return Rect2(owner_screen + hint.position, sz)
