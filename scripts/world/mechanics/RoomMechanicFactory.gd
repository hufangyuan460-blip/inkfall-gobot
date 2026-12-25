extends RefCounted
class_name RoomMechanicFactory
## 《墨劫》T-040 阶段 2 环境机关纯数据装配工厂（仅按 rooms.json mechanics[].type 分发，零房间 ID 硬编码）。


static func build_mechanics(host: Node2D, room_data: Dictionary) -> Array[RoomMechanicBase]:
	var out: Array[RoomMechanicBase] = []
	var list_v: Variant = room_data.get("mechanics", [])
	if typeof(list_v) != TYPE_ARRAY or (list_v as Array).is_empty():
		return out
	var rid: String = str(room_data.get("id", ""))
	for entry_v in (list_v as Array):
		if typeof(entry_v) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = entry_v as Dictionary
		var mech: RoomMechanicBase = _create_by_type(str(cfg.get("type", "")))
		if mech == null:
			push_warning("RoomMechanicFactory: unknown mechanic type '%s'" % str(cfg.get("type", "")))
			continue
		mech.name = "Mech_%s" % str(cfg.get("id", "item"))
		mech.configure(cfg, rid)
		host.add_child(mech)
		out.append(mech)
	return out


static func _create_by_type(mtype: String) -> RoomMechanicBase:
	match mtype:
		"bell_puzzle":
			return BellPuzzleMechanic.new()
		"hanging_lantern":
			return HangingLanternMechanic.new()
		"breakable_wall":
			return BreakableWallMechanic.new()
		"sluice_winch":
			return SluiceWinchMechanic.new()
		"boss_stun_pillar":
			return BossStunPillarMechanic.new()
		_:
			return null
