extends RefCounted
class_name WorldHintClamp
## 世界→HUD 交互提示框屏幕边界 Clamp（480×270 逻辑视口，留 4px 边距）。
## 解决靠屏幕左/右边缘的 NPC / 告示 / 石中剑 / 裂墙 / 引魂灯等提示框被裁切的问题。

const VIEWPORT_SIZE: Vector2 = Vector2(480.0, 270.0)
const MARGIN: float = 4.0
## V9.2 交互提示统一锚定主角头顶上方安全区（56px 站立身高 + 6px 间隔，绝不压角色碰撞框/身体）
const PLAYER_HEAD_H: float = 56.0
const HINT_GAP: float = 20.0
const HINT_Z_INDEX: int = 60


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
	# V9.2：世界交互提示统一待在主角头顶上方（或主角自身微提示）；避免被角色身体遮挡/裁切
	var anchor_node: Node2D = owner_node
	if not owner_node.is_in_group("player") and owner_node.is_inside_tree():
		var pl_v: Node = owner_node.get_tree().get_first_node_in_group("player")
		if pl_v is Node2D and is_instance_valid(pl_v):
			anchor_node = pl_v as Node2D
	var anchor_screen: Vector2 = canvas_xf * anchor_node.global_position
	var sz: Vector2 = measure(hint)
	var desired_screen: Vector2 = Vector2(anchor_screen.x - sz.x * 0.5, anchor_screen.y - PLAYER_HEAD_H - HINT_GAP - sz.y)
	var clamped_screen: Vector2 = clamp_top_left(desired_screen, sz, VIEWPORT_SIZE, margin)
	var local_pos: Vector2 = clamped_screen - owner_screen
	hint.position = local_pos
	if hint is CanvasItem:
		(hint as CanvasItem).z_as_relative = false
		(hint as CanvasItem).z_index = maxi((hint as CanvasItem).z_index, HINT_Z_INDEX)
	return local_pos


static func screen_rect(hint: Control, owner_node: Node2D) -> Rect2:
	if hint == null or owner_node == null or not is_instance_valid(owner_node):
		return Rect2()
	var vp: Viewport = owner_node.get_viewport()
	var canvas_xf: Transform2D = vp.get_canvas_transform() if vp != null else Transform2D.IDENTITY
	var owner_screen: Vector2 = canvas_xf * owner_node.global_position
	var sz: Vector2 = measure(hint)
	return Rect2(owner_screen + hint.position, sz)
