extends Node2D
class_name RoomSceneBase
## 《墨劫》统一房间与立体大地图基类（第一章「外山·禁渡」完整版）：
## - 支持 4 层视差、高低石台/竹木栈道、PointLight2D 暖灯、残破告示牌、精英守关雾门、二阶段 Boss 断桥收紧栏栅；
## - 接入行囊面板（Tab/I/B）、五墨灵盘（K）、引魂灯菜单（E）、开发期 GM 面板（F1）与轻量进场诗句（StoryToast）；
## - 所有模态菜单开启时自动暂停游戏并重置输入防粘滞。

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/Player.tscn")
const TEST_MOB_SCENE: PackedScene = preload("res://scenes/enemies/TestMob.tscn")
const BOSS_MOJIA_SCENE: PackedScene = preload("res://scenes/enemies/BossMojia.tscn")
const BOSS_GATEKEEPER_SCENE: PackedScene = preload("res://scenes/enemies/BossGatekeeper.tscn")
const INVENTORY_PANEL_SCENE: PackedScene = preload("res://scenes/ui/InventoryPanel.tscn")
const SKILL_BOARD_PANEL_SCENE: PackedScene = preload("res://scenes/ui/SkillBoardPanel.tscn")
const SHRINE_LAMP_MENU_SCENE: PackedScene = preload("res://scenes/ui/ShrineLampMenu.tscn")
const DEBUG_PANEL_SCENE: PackedScene = preload("res://scenes/ui/DebugPanel.tscn")

var room_data: Dictionary = {}
var ground_y: float = 230.0
var room_width: float = 480.0
var camera_top: float = 0.0
var is_large_map: bool = false
var player: Player = null
var shrine_lamp: ShrineLamp = null
var hud: GameHud = null
var inventory_panel: InventoryPanel = null
var skill_board_panel: SkillBoardPanel = null
var shrine_menu: ShrineLampMenu = null
var debug_panel: DebugConsole = null
var chests: Array[TreasureChest] = []
var notice_boards: Array[NoticeBoard] = []
var sword_in_stone: SwordInStone = null
var destructibles: Array[DestructibleProp] = []
var breakable_walls: Array[BreakableWall] = []
var skill_scrolls: Array[SkillScrollProp] = []
var active_boss: CharacterBody2D = null
var smith_menu: SmithMenu = null
var chest_reward_popup: ChestRewardPopup = null
var musician_dialog: MusicianDialog = null
var lore_panel: LorePanel = null
var npcs: Array[NpcActor] = []
var lore_tablets: Array[LoreTablet] = []
var shortcut_gates: Array[ShortcutGate] = []
## V9.1 配对双向便捷传送点（双端实体石碑：point_a 前侧锁闭端 / point_b 后侧解锁端）
var paired_warp_points: Array[PairedWarpPoint] = []
## T-041：数据驱动房间环境机关、分支通路入口与渡口试炼
var room_mechanics: Array[RoomMechanicBase] = []
var room_portals: Array[RoomExitPortal] = []
var ferry_trial_manager: FerryTrialManager = null
var ferry_trial_beacon: FerryTrialBeacon = null
var _active_elite_id: String = ""
var chapter_gate: ChapterGate = null
var boss_checkpoint_lamp: BossCheckpointLamp = null
var save_menu: SaveMenuPanel = null
var skill_wheel_overlay: SkillWheelOverlay = null
var _boss_engaged: bool = false
var _boss_engage_x: float = 9999.0
var _bridge_rails_shattered: bool = false
var _bridge_rail_debris_count: int = 0
var _elite_boss_fight_active: bool = false
var _boss_engaged_once_announced: bool = false
var bridge_rails: Array[Node2D] = []
var _enemy_alive_count: int = 0
const EXEC_LOOT_FOUNTAIN_DELAY: float = 0.20
var _last_exec_loot_ids: Array[String] = []
var _pending_exec_pickups: Array[LootPickup] = []
var _last_exec_burst_pos: Vector2 = Vector2.ZERO
var execution_fountain_count: int = 0

var _camera: Camera2D
var _shake_strength: float = 0.0
var _shake_dir: Vector2 = Vector2.RIGHT

# ---- V7.3 相机 Juice：FastNoiseLite 平方衰减 trauma 震屏 + 非缩放推进 + 瞬时微推镜 ----
const TRAUMA_DECAY_PER_SEC: float = 1.35
const TRAUMA_MAX_OFFSET_PX: float = 8.0
const TRAUMA_NOISE_FREQ: float = 90.0
const MICRO_ZOOM_IN_TIME: float = 0.04
const MICRO_ZOOM_OUT_TIME: float = 0.14
const MICRO_ZOOM_MAX: float = 1.08
var camera_trauma: float = 0.0
var camera_shake_offset: Vector2 = Vector2.ZERO
var camera_zoom_current: float = 1.0
var camera_zoom_target: float = 1.0
var micro_zoom_phase: int = 0 # 0 idle / 1 push-in / 2 spring return
var micro_zoom_timer: float = 0.0
var micro_zoom_count: int = 0
var _trauma_time: float = 0.0
var _trauma_noise: FastNoiseLite = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _enemy_cfg_by_id: Dictionary = {}
var _enemy_nodes_by_id: Dictionary = {}
var _transition_armed: bool = false
var _left_gate: MistGate = null
var _right_gate: MistGate = null
var _right_lock_enemy_id: String = ""
var _boss_fight_active: bool = false
var _debug_boss_test_active: bool = false
var _boss_cfg: Dictionary = {}
var _boss_barrier_node: Node2D = null
var _boss_hud_layer: CanvasLayer = null
var _boss_hp_fill: ColorRect = null
var _boss_hp_label: Label = null
var _dark_fog_layer: CanvasLayer = null
var _dark_fog_rect: ColorRect = null


class ModalHotkeyBridge extends Node:
	var owner_room: RoomSceneBase

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _input(event: InputEvent) -> void:
		if owner_room != null:
			owner_room.handle_modal_input(event)


var _room_build_complete: bool = false


func _ready() -> void:
	_rng.randomize()
	_setup_room_static()
	if SceneRouter.consume_staged_room_build():
		# V9.8 路由进入：分帧构建（加载页覆盖期间逐帧推进，避免单帧长阻塞）
		_run_staged_room_build()
		return
	# 直接实例化（旧 28 套测试 / 独立场景）：保持同步一次性构建契约不变
	_build_room_actors_first()
	_build_room_actors_second()
	_build_hud_and_menus()
	_build_save_menu()
	_build_skill_wheel_overlay()
	_finalize_room_setup()
	_room_build_complete = true


func is_room_build_complete() -> bool:
	return _room_build_complete


func _setup_room_static() -> void:
	var rid: String = GameState.current_room_id
	room_data = DataLoader.get_room(rid)
	if room_data.is_empty():
		room_data = DataLoader.get_room(DataLoader.get_default_hub_id())
		GameState.set_current_room(str(room_data.get("id", "camp_temple")))
	else:
		GameState.set_current_room(rid)

	ground_y = float(room_data.get("ground_y", 230.0))
	room_width = float(room_data.get("width", 480.0))
	camera_top = float(room_data.get("camera_top", 0.0))
	is_large_map = room_width > 520.0
	_right_lock_enemy_id = str(room_data.get("lock_right_until_defeated", ""))

	_build_camera()
	ParallaxMapBuilder.build_room_environment(self, room_data)
	_build_collision_bounds()
	_build_shrine_lamp_if_needed()
	_build_notice_boards()
	_build_chests()


func _build_room_actors_first() -> void:
	_spawn_player()
	_build_prologue_elements()
	_build_v7_room_elements()
	_build_paired_warp_points()
	_build_room_portals()
	_build_room_mechanics()
	_build_boss_checkpoint_if_needed()
	_snap_camera_to_player()


func _build_room_portals() -> void:
	room_portals.clear()
	var list_v: Variant = room_data.get("exits", [])
	if typeof(list_v) != TYPE_ARRAY:
		return
	for ex_v in (list_v as Array):
		if typeof(ex_v) != TYPE_DICTIONARY:
			continue
		var portal: RoomExitPortal = RoomExitPortal.new()
		portal.name = "Portal_%s" % str((ex_v as Dictionary).get("id", "exit"))
		portal.configure(ex_v as Dictionary)
		add_child(portal)
		room_portals.append(portal)


func _build_room_mechanics() -> void:
	room_mechanics.clear()
	room_mechanics = RoomMechanicFactory.build_mechanics(self, room_data)
	for m in room_mechanics:
		if m != null and is_instance_valid(m) and m.has_signal("puzzle_solved"):
			m.connect("puzzle_solved", func(_mid: String) -> void:
				GameState.report_bounty_event("bell_puzzle_solved", 1)
			)
	_build_ferry_trial_if_needed()


func _build_ferry_trial_if_needed() -> void:
	ferry_trial_manager = null
	ferry_trial_beacon = null
	var ft_v: Variant = room_data.get("ferry_trial", {})
	if typeof(ft_v) != TYPE_DICTIONARY or (ft_v as Dictionary).is_empty():
		return
	var ft: Dictionary = ft_v as Dictionary
	ferry_trial_manager = FerryTrialManager.new()
	ferry_trial_manager.name = "FerryTrialManager"
	add_child(ferry_trial_manager)
	ferry_trial_manager.setup(self, float(ft.get("x", 860.0)), ground_y, room_width)

	ferry_trial_beacon = FerryTrialBeacon.new()
	ferry_trial_beacon.name = "FerryTrialBeacon"
	ferry_trial_beacon.z_index = 7
	ferry_trial_beacon.configure(ft)
	ferry_trial_beacon.trial_requested.connect(func() -> void:
		if ferry_trial_manager != null and ferry_trial_manager.start_trial():
			ferry_trial_beacon.set_trial_active(true)
	)
	ferry_trial_manager.trial_completed.connect(func(_r: Dictionary) -> void:
		if ferry_trial_beacon != null and is_instance_valid(ferry_trial_beacon):
			ferry_trial_beacon.set_trial_active(false)
	)
	ferry_trial_manager.trial_reset.connect(func(_reason: String) -> void:
		if ferry_trial_beacon != null and is_instance_valid(ferry_trial_beacon):
			ferry_trial_beacon.set_trial_active(false)
	)
	add_child(ferry_trial_beacon)


func get_room_mechanics(mtype: String = "") -> Array[RoomMechanicBase]:
	if mtype.is_empty():
		return room_mechanics.duplicate()
	var out: Array[RoomMechanicBase] = []
	for m in room_mechanics:
		if m != null and is_instance_valid(m) and m.mechanic_type == mtype:
			out.append(m)
	return out


func get_room_portals() -> Array[RoomExitPortal]:
	return room_portals.duplicate()


func _build_room_actors_second() -> void:
	_spawn_enemies()
	_spawn_boss_if_needed()
	_build_mist_gates()


func _run_staged_room_build() -> void:
	SceneRouter.set_room_build_progress(0.08)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SceneRouter.set_room_build_progress(0.20)
	_build_room_actors_first()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SceneRouter.set_room_build_progress(0.38)
	_build_room_actors_second()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SceneRouter.set_room_build_progress(0.55)
	_build_hud_core()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SceneRouter.set_room_build_progress(0.70)
	_build_menu_panels_a()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SceneRouter.set_room_build_progress(0.84)
	_build_menu_panels_b()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	SceneRouter.set_room_build_progress(0.94)
	_build_save_menu()
	_build_skill_wheel_overlay()
	_finalize_room_setup()
	_room_build_complete = true
	SceneRouter.notify_room_ready()


func _finalize_room_setup() -> void:
	var bridge: ModalHotkeyBridge = ModalHotkeyBridge.new()
	bridge.name = "ModalHotkeyBridge"
	bridge.owner_room = self
	add_child(bridge)

	AudioManager.play_bgm(str(room_data.get("bgm", "camp")))
	GameState.screen_shake_requested.connect(_on_screen_shake_requested)
	if not GameState.micro_zoom_requested.is_connected(_on_micro_zoom_requested):
		GameState.micro_zoom_requested.connect(_on_micro_zoom_requested)
	_trauma_noise = FastNoiseLite.new()
	_trauma_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_trauma_noise.frequency = 1.0
	_trauma_noise.seed = 7319
	if _boss_fight_active:
		var pre_trig: String = str(_boss_cfg.get("pre_trigger", "ch1_boss_pre"))
		StoryToast.show_room_poem(GameState.current_room_id, pre_trig)
	else:
		StoryToast.show_room_poem(GameState.current_room_id, "on_enter")

	var arm_timer: SceneTreeTimer = get_tree().create_timer(0.28, false, false, true)
	arm_timer.timeout.connect(func() -> void:
		_transition_armed = true
	)


func _exit_tree() -> void:
	if active_boss != null or _boss_fight_active or _elite_boss_fight_active:
		GameState.set_boss_fight_active(false)
	# V9.4 场景卸载强制保底复位（time_scale=1.0 + paused=false + 清空所有请求）
	GameState.reset_all_time_scale_and_pause("room_exit")
	if GameState.screen_shake_requested.is_connected(_on_screen_shake_requested):
		GameState.screen_shake_requested.disconnect(_on_screen_shake_requested)
	if GameState.micro_zoom_requested.is_connected(_on_micro_zoom_requested):
		GameState.micro_zoom_requested.disconnect(_on_micro_zoom_requested)


func _build_camera() -> void:
	_camera = Camera2D.new()
	_camera.name = "MainCamera"
	if is_large_map:
		_camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
		_camera.limit_left = 0
		_camera.limit_right = int(room_width)
		_camera.limit_top = int(camera_top)
		_camera.limit_bottom = 270
		_camera.position_smoothing_enabled = true
		_camera.position_smoothing_speed = 7.5
		_camera.position = Vector2(240.0, 135.0)
	else:
		_camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
		_camera.position = Vector2.ZERO
	_camera.enabled = true
	add_child(_camera)


func _snap_camera_to_player() -> void:
	if not is_large_map or player == null or _camera == null:
		return
	_camera.position = _compute_camera_target()
	_camera.reset_smoothing()


func _compute_camera_target() -> Vector2:
	if player == null:
		return Vector2(240.0, 135.0)
	var look_ahead: float = float(player.facing) * 28.0
	var tx: float = clampf(player.global_position.x + look_ahead, 240.0, maxf(240.0, room_width - 240.0))
	var ty: float = clampf(player.global_position.y - 38.0, camera_top + 135.0, 135.0)
	return Vector2(tx, ty)


func _build_collision_bounds() -> void:
	var world: StaticBody2D = StaticBody2D.new()
	world.name = "WorldBounds"
	world.collision_layer = 1
	world.collision_mask = 0
	add_child(world)

	var cliff_x: float = float(room_data.get("bridge_cliff_x", 0.0))
	var floor_w: float = (cliff_x + 40.0) if cliff_x > 0.0 else (room_width + 120.0)
	var floor_cx: float = (cliff_x * 0.5) if cliff_x > 0.0 else (room_width * 0.5)

	# 地面裂隙（如序章第 3 幕断崖）：分段生成碰撞，玩家可跳过裂隙、以墨波跨崖射杀对岸远程怪
	var gaps: Array = room_data.get("floor_gaps", []) as Array
	if not gaps.is_empty() and cliff_x <= 0.0:
		var sorted_gaps: Array = gaps.duplicate()
		sorted_gaps.sort_custom(func(a: Variant, b: Variant) -> bool:
			return float((a as Array)[0]) < float((b as Array)[0])
		)
		var cursor: float = -40.0
		for g in sorted_gaps:
			var gx0: float = float((g as Array)[0])
			var gx1: float = float((g as Array)[1])
			if gx0 > cursor + 8.0:
				_add_floor_segment(world, cursor, gx0, ground_y)
			cursor = maxf(cursor, gx1)
		if room_width + 40.0 > cursor + 8.0:
			_add_floor_segment(world, cursor, room_width + 40.0, ground_y)
		# 裂隙底部致命墨渊薄层（坠落即归返引魂灯）
		var abyss_area: Area2D = Area2D.new()
		abyss_area.name = "AbyssFallZone"
		abyss_area.collision_layer = 0
		abyss_area.collision_mask = 2
		abyss_area.monitoring = true
		var abyss_col: CollisionShape2D = CollisionShape2D.new()
		var abyss_rect: RectangleShape2D = RectangleShape2D.new()
		abyss_rect.size = Vector2(room_width + 80.0, 24.0)
		abyss_col.shape = abyss_rect
		abyss_col.position = Vector2(room_width * 0.5, 286.0)
		abyss_area.add_child(abyss_col)
		abyss_area.body_entered.connect(func(body: Node) -> void:
			if body.is_in_group("player") and body.has_method("take_hit"):
				body.call("take_hit", 999, body.global_position.x, null, false)
		)
		add_child(abyss_area)
	else:
		_add_floor_segment(world, floor_cx - floor_w * 0.5, floor_cx + floor_w * 0.5, ground_y)

	if str(room_data.get("left_room", "")).is_empty():
		var left_wall: CollisionShape2D = CollisionShape2D.new()
		var lw_shape: RectangleShape2D = RectangleShape2D.new()
		lw_shape.size = Vector2(20.0, 420.0)
		left_wall.shape = lw_shape
		left_wall.position = Vector2(8.0, 100.0)
		world.add_child(left_wall)

	if cliff_x > 0.0:
		# 断桥右侧悬空断崖处防坠入空气墙（视觉上呈现彻底断裂于白茫茫空墨雾中）
		var cliff_wall: CollisionShape2D = CollisionShape2D.new()
		var cw_shape: RectangleShape2D = RectangleShape2D.new()
		cw_shape.size = Vector2(20.0, 420.0)
		cliff_wall.shape = cw_shape
		cliff_wall.position = Vector2(cliff_x, 100.0)
		world.add_child(cliff_wall)
	elif str(room_data.get("right_room", "")).is_empty():
		var right_wall: CollisionShape2D = CollisionShape2D.new()
		var rw_shape: RectangleShape2D = RectangleShape2D.new()
		rw_shape.size = Vector2(20.0, 420.0)
		right_wall.shape = rw_shape
		right_wall.position = Vector2(room_width - 8.0, 100.0)
		world.add_child(right_wall)


func _add_floor_segment(world: StaticBody2D, x0: float, x1: float, p_ground_y: float) -> void:
	if x1 <= x0:
		return
	var floor_col: CollisionShape2D = CollisionShape2D.new()
	var floor_shape: RectangleShape2D = RectangleShape2D.new()
	floor_shape.size = Vector2(x1 - x0, 40.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector2((x0 + x1) * 0.5, p_ground_y + 20.0)
	world.add_child(floor_col)


func _build_shrine_lamp_if_needed() -> void:
	if not bool(room_data.get("has_shrine_lamp", false)):
		return
	shrine_lamp = ShrineLamp.new()
	shrine_lamp.name = "ShrineLamp"
	shrine_lamp.position = Vector2(float(room_data.get("shrine_lamp_x", 244.0)), ground_y)
	shrine_lamp.z_index = 2
	add_child(shrine_lamp)


func _build_notice_boards() -> void:
	notice_boards.clear()
	var list: Array = room_data.get("notice_boards", []) as Array
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var nb: NoticeBoard = NoticeBoard.new()
		nb.name = "NoticeBoard_%s" % str((entry as Dictionary).get("id", "notice"))
		nb.z_index = 4
		nb.configure(entry as Dictionary)
		add_child(nb)
		notice_boards.append(nb)


func _build_chests() -> void:
	chests.clear()
	var list: Array = room_data.get("chests", [])
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var cid_chk: String = str((entry as Dictionary).get("id", "chest"))
		if GameState.is_chest_opened(cid_chk, GameState.current_room_id) or GameState.is_world_object_consumed("chest", cid_chk, GameState.current_room_id):
			continue
		var chest: TreasureChest = TreasureChest.new()
		chest.name = "Chest_%s" % str((entry as Dictionary).get("id", "chest"))
		chest.z_index = 5
		chest.configure(entry as Dictionary)
		add_child(chest)
		chests.append(chest)


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate() as Player
	player.name = "Player"
	player.z_index = 10
	var spawns: Dictionary = room_data.get("spawns", {}) as Dictionary
	var spawn_x: float = float(spawns.get(GameState.pending_spawn_key, spawns.get("default", 188.0)))
	var spawn_ys: Dictionary = room_data.get("spawn_y", {}) as Dictionary
	var sy: float = float(spawn_ys.get(GameState.pending_spawn_key, spawn_ys.get("default", ground_y)))
	player.position = Vector2(spawn_x, sy)
	add_child(player)
	var restored: Variant = GameState.consume_pending_restore_position(GameState.current_room_id)
	if typeof(restored) == TYPE_VECTOR2:
		var rp: Vector2 = restored as Vector2
		player.global_position = Vector2(clampf(rp.x, 20.0, maxf(40.0, room_width - 20.0)), clampf(rp.y, 40.0, ground_y + 40.0))
		player.velocity = Vector2.ZERO
	# V9.1 配对传送落点：精准落于另一端安全坐标（避开墙体/悬崖）+ ~0.45s 落地短无敌
	var warped: Variant = GameState.consume_pending_warp_landing(GameState.current_room_id)
	var warp_landed: bool = false
	if typeof(warped) == TYPE_VECTOR2:
		var wpos: Vector2 = warped as Vector2
		player.global_position = Vector2(clampf(wpos.x, 24.0, maxf(48.0, room_width - 24.0)), clampf(wpos.y, 40.0, ground_y))
		player.velocity = Vector2.ZERO
		warp_landed = true
	if GameState.pending_spawn_key == "from_right":
		player.set_facing(-1)
	else:
		player.set_facing(1)
	if warp_landed:
		player.set_facing(1)
		# 立即短无敌 + 若正处于墨水淡入过渡，则淡入结束瞬间再续满 ~0.45s（保证落地现身起全程防落点受击）
		player.grant_landing_invulnerability(GameState.WARP_LANDING_INVULN_SEC)
		if SceneRouter.is_transitioning:
			if not SceneRouter.transition_finished.is_connected(_on_transition_finished_warp_invuln):
				SceneRouter.transition_finished.connect(_on_transition_finished_warp_invuln, CONNECT_ONE_SHOT)


func _on_transition_finished_warp_invuln() -> void:
	if player != null and is_instance_valid(player):
		player.grant_landing_invulnerability(GameState.WARP_LANDING_INVULN_SEC)


func _build_prologue_elements() -> void:
	sword_in_stone = null
	destructibles.clear()
	breakable_walls.clear()
	skill_scrolls.clear()

	# 1. 序章第 1 幕：石中剑 + 漆黑墨雾与腰间残灯
	var sis_cfg: Variant = room_data.get("sword_in_stone", {})
	if typeof(sis_cfg) == TYPE_DICTIONARY and not (sis_cfg as Dictionary).is_empty():
		var sword_wid: String = GameState.make_world_id("sword", str((sis_cfg as Dictionary).get("trigger", "prologue_draw_sword")), GameState.current_room_id)
		if not GameState.is_world_consumed(sword_wid) and not GameState.prologue_sword_drawn:
			sword_in_stone = SwordInStone.new()
			sword_in_stone.name = "SwordInStone"
			sword_in_stone.z_index = 6
			sword_in_stone.configure(sis_cfg as Dictionary)
			sword_in_stone.set("world_id", sword_wid)
			sword_in_stone.sword_drawn.connect(_on_prologue_sword_drawn)
			add_child(sword_in_stone)

	if bool(room_data.get("darkness_fog", false)) and not GameState.prologue_sword_drawn:
		_dark_fog_layer = CanvasLayer.new()
		_dark_fog_layer.name = "PrologueDarkFogLayer"
		_dark_fog_layer.layer = 18
		add_child(_dark_fog_layer)
		_dark_fog_rect = ColorRect.new()
		_dark_fog_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dark_fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dark_fog_rect.color = Color(0.02, 0.03, 0.04, 0.56)
		_dark_fog_layer.add_child(_dark_fog_rect)
		if player != null:
			player.lantern_aura_enabled = true
			player.combat_enabled = false
			player.show_micro_hint("前行寻石中剑", 2.4)

	# 2. 可劈碎场景物件（烂木栅栏 / 残旧陶罐）
	var d_list: Array = room_data.get("destructibles", []) as Array
	for i in range(d_list.size()):
		var entry: Variant = d_list[i]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d_kind: String = str((entry as Dictionary).get("kind", "prop"))
		var d_wid: String = GameState.make_world_id("destructible", d_kind, GameState.current_room_id, i)
		if GameState.is_world_consumed(d_wid):
			continue
		var prop: DestructibleProp = DestructibleProp.new()
		prop.name = "Destructible_%d" % i
		prop.z_index = 7
		prop.configure(entry as Dictionary)
		prop.set("world_id", d_wid)
		add_child(prop)
		destructibles.append(prop)

	# 3. 显眼裂纹可破旧墙（隐藏暗室）
	var w_list: Array = room_data.get("breakable_walls", []) as Array
	for entry in w_list:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var wall_id_chk: String = str((entry as Dictionary).get("id", "wall"))
		if GameState.is_world_object_consumed("wall", wall_id_chk, GameState.current_room_id):
			continue
		var wall: BreakableWall = BreakableWall.new()
		wall.name = "BreakableWall_%s" % wall_id_chk
		wall.z_index = 8
		wall.configure(entry as Dictionary)
		add_child(wall)
		breakable_walls.append(wall)

	# 4. 暗室残简（解锁主动墨技）
	var s_list: Array = room_data.get("skill_scrolls", []) as Array
	for entry in s_list:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var sc_id_chk: String = str((entry as Dictionary).get("id", "scroll"))
		if GameState.is_world_object_consumed("scroll", sc_id_chk, GameState.current_room_id):
			continue
		var sc: SkillScrollProp = SkillScrollProp.new()
		sc.name = "SkillScroll_%s" % sc_id_chk
		sc.z_index = 7
		sc.configure(entry as Dictionary)
		add_child(sc)
		skill_scrolls.append(sc)


func _on_prologue_sword_drawn(_item_id: String) -> void:
	if player != null:
		player.combat_enabled = true
		player.lantern_aura_enabled = false
		player.show_micro_hint("{gc:light_attack} 挥剑劈木碎陶", 2.2)
	if _dark_fog_rect != null and is_instance_valid(_dark_fog_rect):
		var tw: Tween = create_tween()
		tw.tween_property(_dark_fog_rect, "color:a", 0.0, 0.72)
		tw.tween_callback(func() -> void:
			if _dark_fog_layer != null and is_instance_valid(_dark_fog_layer):
				_dark_fog_layer.queue_free()
				_dark_fog_layer = null
				_dark_fog_rect = null
		)


func _build_v7_room_elements() -> void:
	npcs.clear()
	lore_tablets.clear()
	shortcut_gates.clear()
	chapter_gate = null

	for entry in (room_data.get("npcs", []) as Array):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var npc: NpcActor = NpcActor.new()
		npc.name = "Npc_%s" % str((entry as Dictionary).get("id", "npc"))
		npc.z_index = 6
		npc.configure(entry as Dictionary)
		npc.npc_interacted.connect(_on_npc_interacted)
		add_child(npc)
		npcs.append(npc)

	for entry in (room_data.get("lore_tablets", []) as Array):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var tab_id_chk: String = str((entry as Dictionary).get("id", "lore"))
		if GameState.is_world_object_consumed("lore_tablet", tab_id_chk, GameState.current_room_id) or GameState.is_lore_collected(tab_id_chk):
			continue
		var tab: LoreTablet = LoreTablet.new()
		tab.name = "LoreTablet_%s" % tab_id_chk
		tab.z_index = 5
		tab.configure(entry as Dictionary)
		add_child(tab)
		lore_tablets.append(tab)

	# V9.2 全图捷径统一替换为配对传送石碑（PairedWarpPoint），不再生成旧捷径铁门 ShortcutGate 实体/碰撞/贴图
	shortcut_gates.clear()

	var c2: Variant = room_data.get("chapter2_gate", {})
	if typeof(c2) == TYPE_DICTIONARY and not (c2 as Dictionary).is_empty():
		chapter_gate = ChapterGate.new()
		chapter_gate.name = "Chapter2SealGate"
		chapter_gate.z_index = 8
		chapter_gate.configure(c2 as Dictionary)
		add_child(chapter_gate)


func get_shortcut_gate(gate_id: String) -> ShortcutGate:
	for g in shortcut_gates:
		if g != null and is_instance_valid(g) and g.gate_id == gate_id:
			return g
	return null


## V9.1 按当前房间数据挂出所有配对传送点实体（两端均必须可见可交互，严禁隐形空气墙）
func _build_paired_warp_points() -> void:
	paired_warp_points.clear()
	var entries: Array[Dictionary] = DataLoader.get_warp_points_for_room(GameState.current_room_id)
	for entry in entries:
		var pid: String = str(entry.get("pair_id", ""))
		var end_key: String = str(entry.get("end", "a"))
		if pid.is_empty():
			continue
		var wp: PairedWarpPoint = PairedWarpPoint.new()
		wp.name = "PairedWarp_%s_%s" % [pid, end_key]
		wp.z_index = 7
		wp.configure(entry)
		add_child(wp)
		paired_warp_points.append(wp)


func get_paired_warp_point(pair_id: String, end_key: String = "") -> PairedWarpPoint:
	for wp in paired_warp_points:
		if wp == null or not is_instance_valid(wp):
			continue
		if wp.pair_id == pair_id and (end_key.is_empty() or wp.warp_end == end_key):
			return wp
	return null


func _on_npc_interacted(npc_id: String) -> void:
	if npc_id == "npc_blacksmith" and smith_menu != null:
		_close_all_modals()
		smith_menu.open_menu()
	elif npc_id == "npc_blind_musician" and musician_dialog != null:
		_close_all_modals()
		musician_dialog.open_dialog()


func _on_musician_lore_review() -> void:
	if musician_dialog != null and musician_dialog.is_open():
		musician_dialog.close_dialog()
	if lore_panel != null:
		lore_panel.open_panel()


func _on_inventory_lore_review() -> void:
	if inventory_panel != null and inventory_panel.is_open():
		inventory_panel.close_panel()
	if lore_panel != null:
		lore_panel.open_panel()


func _spawn_enemies() -> void:
	_enemy_cfg_by_id.clear()
	_enemy_nodes_by_id.clear()
	var enemies: Array = room_data.get("enemies", [])
	for entry in enemies:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = entry as Dictionary
		var eid: String = str(cfg.get("id", ""))
		if GameState.is_enemy_defeated(eid):
			continue
		_enemy_cfg_by_id[eid] = cfg
		var mob: TestMob = TEST_MOB_SCENE.instantiate() as TestMob
		mob.name = "Enemy_%s" % eid
		mob.z_index = 9
		mob.configure(cfg, ground_y)
		mob.defeated.connect(_on_enemy_defeated)
		if mob.is_stage3_elite:
			mob.hp_updated.connect(_on_stage3_elite_hp_updated.bind(eid))
		add_child(mob)
		_enemy_nodes_by_id[eid] = mob
	_enemy_alive_count = _enemy_nodes_by_id.size()


func _on_stage3_elite_hp_updated(cur_hp: int, mx_hp: int, title: String, eid: String) -> void:
	if active_boss != null and _boss_fight_active:
		return
	if cur_hp <= 0:
		if _active_elite_id == eid:
			_active_elite_id = ""
			if _boss_hud_layer != null and is_instance_valid(_boss_hud_layer):
				_boss_hud_layer.queue_free()
				_boss_hud_layer = null
				_boss_hp_fill = null
				_boss_hp_label = null
		return
	if _active_elite_id != eid or _boss_hud_layer == null or not is_instance_valid(_boss_hud_layer):
		_active_elite_id = eid
		_build_boss_hp_bar("隐藏精英 · %s" % title, mx_hp)
	if _boss_hp_fill != null:
		var ratio: float = clampf(float(cur_hp) / float(maxi(1, mx_hp)), 0.0, 1.0)
		_boss_hp_fill.size.x = round(238.0 * ratio)
		_boss_hp_fill.color = Color(0.84, 0.24, 0.18, 0.98)
	if _boss_hp_label != null:
		_boss_hp_label.text = "隐藏精英 · %s  %d/%d" % [title, maxi(0, cur_hp), maxi(1, mx_hp)]


func _build_boss_checkpoint_if_needed() -> void:
	boss_checkpoint_lamp = null
	var bc: Variant = room_data.get("boss_checkpoint", {})
	if typeof(bc) != TYPE_DICTIONARY or (bc as Dictionary).is_empty():
		return
	boss_checkpoint_lamp = BossCheckpointLamp.new()
	boss_checkpoint_lamp.name = "BossCheckpointLamp"
	boss_checkpoint_lamp.z_index = 7
	boss_checkpoint_lamp.configure(bc as Dictionary)
	boss_checkpoint_lamp.lamp_interacted.connect(_on_boss_checkpoint_interacted)
	add_child(boss_checkpoint_lamp)


func _on_boss_checkpoint_interacted() -> void:
	if save_menu == null:
		return
	_close_all_modals()
	save_menu.open_menu("checkpoint", GameState.active_save_slot)


func _spawn_boss_if_needed() -> void:
	var bcfg: Variant = room_data.get("boss", {})
	if typeof(bcfg) != TYPE_DICTIONARY or (bcfg as Dictionary).is_empty():
		return
	_boss_cfg = bcfg as Dictionary
	var bid: String = str(_boss_cfg.get("id", "ch1_boss_mojia"))
	if GameState.is_permanent_enemy_defeated(bid):
		return

	_boss_fight_active = true
	_bridge_rails_shattered = false
	_bridge_rail_debris_count = 0
	_boss_engaged = (boss_checkpoint_lamp == null)
	var boss_kind: String = str(_boss_cfg.get("boss_kind", "mojia"))
	if boss_kind == "gatekeeper":
		active_boss = BOSS_GATEKEEPER_SCENE.instantiate() as BossGatekeeper
	else:
		active_boss = BOSS_MOJIA_SCENE.instantiate() as BossMojia
	active_boss.name = "Boss_%s" % bid
	active_boss.z_index = 9
	active_boss.call("configure", _boss_cfg)
	# Boss 门前存档点：Boss 初始沉睡，开战前允许落灯存盘；踏入战区/受击即唤醒并禁存
	if boss_checkpoint_lamp != null:
		active_boss.call("set_awake", false)
		var bc_x: float = boss_checkpoint_lamp.global_position.x
		var bx: float = float(_boss_cfg.get("x", 580.0))
		_boss_engage_x = clampf(bx - 320.0, bc_x + 90.0, bx - 80.0)
		GameState.set_boss_fight_active(false)
	else:
		_boss_engage_x = 0.0
		GameState.set_boss_fight_active(true)
	active_boss.connect("phase_changed", _on_boss_phase_changed)
	active_boss.connect("boss_defeated", _on_boss_defeated)
	active_boss.connect("hp_updated", _on_boss_hp_updated)
	add_child(active_boss)

	# 进场雾封退路（防战中退房）
	var al: float = float(_boss_cfg.get("arena_left", 24.0))
	var ar: float = float(_boss_cfg.get("arena_right", 546.0))
	_rebuild_boss_barriers(al, ar, false)
	_build_bridge_rails(al, ar)
	for m in room_mechanics:
		if m != null and is_instance_valid(m):
			m.reset_for_boss_retry()
	_build_boss_hp_bar(str(_boss_cfg.get("name", "守桥人 · 墨蛟")), int(active_boss.get("max_hp")))
	# V8.4 进入 Boss 房自动于门前灯台安全点存档（记录房间+近 Boss 坐标+玩家状态；战中手动存档仍禁）
	var auto_safe: Vector2 = Vector2(clampf(float(_boss_cfg.get("x", 580.0)) - 120.0, 40.0, maxf(40.0, room_width - 40.0)), ground_y)
	if boss_checkpoint_lamp != null:
		auto_safe = Vector2(clampf(boss_checkpoint_lamp.global_position.x + 18.0, 24.0, maxf(24.0, room_width - 24.0)), ground_y)
	GameState.auto_save_pre_boss(GameState.current_room_id, auto_safe, bid)


func debug_refresh_boss(boss_id: String = "") -> bool:
	# V8.4 开发期 GM「刷新 Boss」：仅 Debug 构建可用，重新生成满状态活体 Boss 且不污染正式进度
	if not OS.is_debug_build():
		return false
	if _boss_cfg.is_empty():
		return false
	var bid: String = str(_boss_cfg.get("id", ""))
	if not boss_id.is_empty() and boss_id != bid:
		return false
	if active_boss != null and is_instance_valid(active_boss):
		if active_boss.get_parent() == self:
			remove_child(active_boss)
		active_boss.queue_free()
	active_boss = null
	var boss_kind: String = str(_boss_cfg.get("boss_kind", "mojia"))
	if boss_kind == "gatekeeper":
		active_boss = BOSS_GATEKEEPER_SCENE.instantiate() as BossGatekeeper
	else:
		active_boss = BOSS_MOJIA_SCENE.instantiate() as BossMojia
	active_boss.name = "Boss_%s" % bid
	active_boss.z_index = 9
	active_boss.call("configure", _boss_cfg)
	if active_boss.has_method("set_debug_test_reset"):
		active_boss.call("set_debug_test_reset", true)
	if not active_boss.is_connected("phase_changed", Callable(self, "_on_boss_phase_changed")):
		active_boss.connect("phase_changed", _on_boss_phase_changed)
	if not active_boss.is_connected("boss_defeated", Callable(self, "_on_boss_defeated")):
		active_boss.connect("boss_defeated", _on_boss_defeated)
	if not active_boss.is_connected("hp_updated", Callable(self, "_on_boss_hp_updated")):
		active_boss.connect("hp_updated", _on_boss_hp_updated)
	add_child(active_boss)
	# 测试重置：满血/回韧/phase1/AI/门禁/临时击杀标记全部复位；不改正式 boss_killed 标记、不写存档
	_debug_boss_test_active = true
	_boss_fight_active = true
	_boss_engaged = true
	_boss_engaged_once_announced = true
	_bridge_rails_shattered = false
	_bridge_rail_debris_count = 0
	GameState.set_boss_fight_active(true)
	GameState.set_skill_wheel_active(false)
	var al: float = float(_boss_cfg.get("arena_left", 24.0))
	var ar: float = float(_boss_cfg.get("arena_right", 546.0))
	_rebuild_boss_barriers(al, ar, false)
	_build_bridge_rails(al, ar)
	for m in room_mechanics:
		if m != null and is_instance_valid(m):
			m.reset_for_boss_retry()
	_build_boss_hp_bar(str(_boss_cfg.get("name", "守桥人 · 墨蛟")), int(active_boss.get("max_hp")))
	_on_boss_hp_updated(int(active_boss.get("current_hp")), int(active_boss.get("max_hp")), int(active_boss.get("phase")))
	return true


func is_debug_boss_test_active() -> bool:
	return _debug_boss_test_active


func _build_bridge_rails(left_x: float, right_x: float) -> void:
	for r in bridge_rails:
		if r != null and is_instance_valid(r):
			r.queue_free()
	bridge_rails.clear()
	for side in [["left", left_x], ["right", right_x]]:
		var rail: Node2D = Node2D.new()
		rail.name = "BridgeRail_%s" % str(side[0])
		rail.z_index = 14
		rail.position = Vector2(float(side[1]), ground_y)
		rail.set_meta("rail_side", str(side[0]))
		var post: Polygon2D = Polygon2D.new()
		var rx: float = -4.0 if str(side[0]) == "left" else -3.0
		post.polygon = PackedVector2Array([
			Vector2(rx, -74.0), Vector2(rx + 8.0, -74.0), Vector2(rx + 8.0, 0.0), Vector2(rx, 0.0),
		])
		post.color = Color(0.30, 0.35, 0.38, 0.92)
		rail.add_child(post)
		var bar: Polygon2D = Polygon2D.new()
		bar.position = Vector2(0.0, -56.0)
		bar.polygon = PackedVector2Array([Vector2(-18.0, -3.0), Vector2(18.0, -3.0), Vector2(18.0, 3.0), Vector2(-18.0, 3.0)])
		bar.color = Color(0.36, 0.42, 0.45, 0.86)
		rail.add_child(bar)
		add_child(rail)
		bridge_rails.append(rail)


func _shatter_bridge_rails() -> void:
	if _bridge_rails_shattered:
		return
	_bridge_rails_shattered = true
	_bridge_rail_debris_count = 0
	for r in bridge_rails:
		if r == null or not is_instance_valid(r):
			continue
		var rp: Vector2 = (r as Node2D).global_position
		_bridge_rail_debris_count += 1
		var debris: CPUParticles2D = CPUParticles2D.new()
		debris.name = "BridgeRailDebris"
		debris.global_position = rp + Vector2(0.0, -42.0)
		debris.one_shot = true
		debris.explosiveness = 0.92
		debris.amount = 22
		debris.lifetime = 0.72
		debris.direction = Vector2(-1.0 if str(r.get_meta("rail_side", "left")) == "left" else 1.0, -0.7)
		debris.spread = 46.0
		debris.gravity = Vector2(0.0, 440.0)
		debris.initial_velocity_min = 60.0
		debris.initial_velocity_max = 170.0
		debris.scale_amount_min = 2.4
		debris.scale_amount_max = 5.2
		debris.color = Color(0.34, 0.39, 0.42, 0.95)
		add_child(debris)
		debris.emitting = true
		var tw: Tween = debris.create_tween()
		tw.tween_interval(0.9)
		tw.tween_callback(debris.queue_free)
		(r as Node2D).visible = false


func are_bridge_rails_shattered() -> bool:
	return _bridge_rails_shattered


func get_bridge_rail_debris_count() -> int:
	return _bridge_rail_debris_count


func get_boss_arena_bounds() -> Dictionary:
	if active_boss == null:
		return {}
	return {
		"left": float(active_boss.get("arena_left")),
		"right": float(active_boss.get("arena_right")),
		"rails_shattered": _bridge_rails_shattered,
		"debris_count": _bridge_rail_debris_count,
	}


func engage_boss() -> bool:
	if active_boss == null:
		return false
	if GameState.boss_checkpoint_room_id != GameState.current_room_id:
		var safe_p: Vector2 = Vector2(clampf(float(_boss_cfg.get("x", 580.0)) - 120.0, 40.0, maxf(40.0, room_width - 40.0)), ground_y)
		if boss_checkpoint_lamp != null:
			safe_p = Vector2(clampf(boss_checkpoint_lamp.global_position.x + 18.0, 24.0, maxf(24.0, room_width - 24.0)), ground_y)
		GameState.auto_save_pre_boss(GameState.current_room_id, safe_p, str(_boss_cfg.get("id", "")))
	_boss_engaged = true
	GameState.set_boss_fight_active(true)
	if active_boss.has_method("wake_up"):
		active_boss.call("wake_up")
	if not _boss_engaged_once_announced:
		_boss_engaged_once_announced = true
		StoryToast.show_notice("劫战已起 · 战中不可落灯存档！", Color(0.92, 0.36, 0.26, 1.0))
	return true


func is_boss_fight_engaged() -> bool:
	return GameState.is_boss_fight_active()


func _on_save_menu_game_loaded(_slot: int) -> void:
	if save_menu != null and save_menu.is_open():
		save_menu.close_menu()
	GameState.request_input_reset("save_menu_load")
	SceneRouter.go_to_room(GameState.current_room_id, "default")


func _rebuild_boss_barriers(left_x: float, right_x: float, phase2_red: bool) -> void:
	if _boss_barrier_node != null and is_instance_valid(_boss_barrier_node):
		_boss_barrier_node.queue_free()
	_boss_barrier_node = Node2D.new()
	_boss_barrier_node.name = "BossArenaBarriers"
	_boss_barrier_node.z_index = 15
	add_child(_boss_barrier_node)

	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_boss_barrier_node.add_child(body)

	for bx in [left_x, right_x]:
		var col: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(12.0, 260.0)
		col.shape = rect
		col.position = Vector2(bx, ground_y - 120.0)
		body.add_child(col)

		# 视觉墨雾栏栅（二阶段收紧时呈朱砂红裂纹桥栏）
		var pillar: Polygon2D = Polygon2D.new()
		pillar.polygon = PackedVector2Array([
			Vector2(bx - 4.0, ground_y - 135.0),
			Vector2(bx + 4.0, ground_y - 135.0),
			Vector2(bx + 4.0, ground_y),
			Vector2(bx - 4.0, ground_y),
		])
		pillar.color = Color(0.76, 0.22, 0.18, 0.65) if phase2_red else Color(0.10, 0.14, 0.16, 0.55)
		_boss_barrier_node.add_child(pillar)


func _build_boss_hp_bar(boss_name: String, mx_hp: int) -> void:
	if _boss_hud_layer != null and is_instance_valid(_boss_hud_layer):
		_boss_hud_layer.queue_free()
	_boss_hud_layer = null
	_boss_hp_fill = null
	_boss_hp_label = null
	_boss_hud_layer = CanvasLayer.new()
	_boss_hud_layer.name = "BossHudLayer"
	_boss_hud_layer.layer = 42
	add_child(_boss_hud_layer)

	var root_c: Control = Control.new()
	root_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_hud_layer.add_child(root_c)

	var bg: ColorRect = ColorRect.new()
	bg.position = Vector2(120.0, 214.0)
	bg.size = Vector2(240.0, 7.0)
	bg.color = Color(0.05, 0.06, 0.08, 0.90)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_c.add_child(bg)

	_boss_hp_fill = ColorRect.new()
	_boss_hp_fill.position = Vector2(121.0, 215.0)
	_boss_hp_fill.size = Vector2(238.0, 5.0)
	_boss_hp_fill.color = Color(0.84, 0.26, 0.22, 0.96)
	_boss_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_c.add_child(_boss_hp_fill)

	_boss_hp_label = Label.new()
	_boss_hp_label.position = Vector2(40, 198)
	_boss_hp_label.add_theme_constant_override("outline_size", 2)
	_boss_hp_label.size = Vector2(400.0, 14.0)
	_boss_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.80, 1.0))
	_boss_hp_label.text = "%s  ·  一阶段  %d/%d" % [boss_name, mx_hp, mx_hp]
	root_c.add_child(_boss_hp_label)


func _on_boss_hp_updated(cur: int, mx: int, ph: int) -> void:
	if _boss_hp_fill == null or _boss_hp_label == null:
		return
	var ratio: float = clampf(float(cur) / float(maxi(1, mx)), 0.0, 1.0)
	_boss_hp_fill.size.x = round(238.0 * ratio)
	_boss_hp_fill.color = Color(0.92, 0.34, 0.20, 0.98) if ph >= 2 else Color(0.84, 0.26, 0.22, 0.96)
	var p2_txt: String = "二阶段·炽墨狂袭" if str(_boss_cfg.get("boss_kind", "mojia")) == "gatekeeper" else "二阶段·残桥收紧"
	if ph >= 3:
		p2_txt = "三阶段·残血狂潮"
	var ph_txt: String = p2_txt if ph >= 2 else "一阶段"
	_boss_hp_label.text = "%s  ·  %s  %d/%d" % [str(_boss_cfg.get("name", "守桥人 · 墨蛟")), ph_txt, cur, mx]


func _on_boss_phase_changed(new_phase: int) -> void:
	var bname: String = str(_boss_cfg.get("name", "守桥人 · 墨蛟"))
	if new_phase == 2:
		var p2_l: float = float(_boss_cfg.get("phase2_left", 168.0))
		var p2_r: float = float(_boss_cfg.get("phase2_right", 792.0))
		_shatter_bridge_rails()
		_rebuild_boss_barriers(p2_l, p2_r, true)
		if active_boss != null and active_boss.has_method("set_arena_bounds"):
			active_boss.call("set_arena_bounds", p2_l, p2_r)
		if player != null:
			player.global_position.x = clampf(player.global_position.x, p2_l + 14.0, p2_r - 14.0)
		GameState.trigger_screen_shake(7.2, Vector2(0.0, 1.0))
		if str(_boss_cfg.get("boss_kind", "mojia")) == "gatekeeper":
			StoryToast.show_notice("%s 炽墨爆发 · 琥珀残火坠星 + 红光连斩来袭！" % bname, Color(0.92, 0.36, 0.26, 1.0))
		else:
			StoryToast.show_notice("墨蛟怒吼 · 断桥两侧栏栅向内收紧！墨浪翻涌！", Color(0.92, 0.36, 0.26, 1.0))
	elif new_phase >= 3:
		StoryToast.show_notice("%s 残血狂潮 · 墨浪连环，背水一搏！" % bname, Color(0.96, 0.32, 0.22, 1.0))
		GameState.trigger_screen_shake(8.0, Vector2(0.0, -1.0))


func _on_boss_defeated(_boss_id: String, drop_pos: Vector2) -> void:
	_boss_fight_active = false
	_boss_engaged = false
	GameState.set_boss_fight_active(false)
	GameState.set_skill_wheel_active(false)
	_enemy_alive_count = 0
	if _boss_barrier_node != null and is_instance_valid(_boss_barrier_node):
		_boss_barrier_node.queue_free()
		_boss_barrier_node = null
	if _boss_hud_layer != null and is_instance_valid(_boss_hud_layer):
		_boss_hud_layer.queue_free()
		_boss_hud_layer = null
	if _debug_boss_test_active:
		_debug_boss_test_active = false
		StoryToast.show_notice("[GM测试] 刷新 Boss 已击倒 · 正式进度与存档未改动", Color(0.86, 0.78, 0.62, 1.0))
		return

	# V9.7 门禁真理源：正式击杀写入 boss_defeated_ids（调试刷新不写）
	var killed_boss_id: String = str(_boss_cfg.get("id", ""))
	if killed_boss_id.is_empty() and active_boss != null and active_boss.get("boss_id") != null:
		killed_boss_id = str(active_boss.get("boss_id"))
	GameState.mark_boss_defeated(killed_boss_id)
	MasterySystem.add_mastery_to_equipped(12)
	var was_exec: bool = active_boss != null and bool(active_boss.get("was_executed"))
	var roll_times: int = 2 if was_exec else 1
	for _r in range(roll_times):
		var bundle: Dictionary = LootChestSystem.roll_enemy_loot(GameState.current_chapter_id, "boss", float(GameState.computed_stats.get("drop_rate", 0.0)), true)
		LootChestSystem.grant_loot_bundle(bundle, true, false)

	var drops: Array[String] = []
	for g in (_boss_cfg.get("guaranteed_drops", ["chest_vermilion", "key_seal"]) as Array):
		drops.append(str(g))
	var spread: float = -12.0 * float(maxi(0, drops.size() - 1)) * 0.5
	_last_exec_loot_ids.clear()
	_pending_exec_pickups.clear()
	for i in range(drops.size()):
		_last_exec_loot_ids.append(drops[i])
		_spawn_loot_pickup(drops[i], drop_pos + Vector2(spread + float(i) * 16.0, 0.0), was_exec, drop_pos)

	# 序章第 5 幕终幕：山门洞开 + 《墨劫》水墨巨型标题亮相并无缝切入第一章荒灯亭
	var title_target: String = str(_boss_cfg.get("cinematic_title_into", ""))
	if not title_target.is_empty():
		GameState.prologue_cleared = true
		GameState.ensure_chapter_lamp()
		GameState.save_game()
		var door_panel: Node = find_child("GateDoorPanels", true, false)
		if door_panel is CanvasItem:
			var dtw: Tween = create_tween()
			dtw.tween_property(door_panel, "modulate:a", 0.0, 0.9)
		StoryToast.show_room_poem(GameState.current_room_id, str(_boss_cfg.get("post_trigger", "prologue_gatekeeper_post")))
		var rev_timer: SceneTreeTimer = get_tree().create_timer(1.2, false)
		rev_timer.timeout.connect(func() -> void:
			InkExecutionOverlay.play_prologue_title_reveal(title_target)
		)
		return

	# 第一章关底：朱砂匣/赤印钥/半张旧封条 + 第二章封印门 + 章末悬念字幕
	GameState.mark_chapter2_seal_opened()
	if chapter_gate != null:
		chapter_gate.call("_sync_visual")
	StoryToast.show_notice("第一章完 · 章末悬念：山门之外，究竟还剩什么？第二章「内观·藏讳」封印门已应声开启。", Color(0.92, 0.80, 0.56, 1.0))
	StoryToast.show_room_poem(GameState.current_room_id, str(_boss_cfg.get("post_trigger", "ch1_boss_post")))
	GameState.toast_requested.emit("第二章封印门已开启 · 可前往断桥尽头调查（预留章节）")
	var drop_timer: SceneTreeTimer = get_tree().create_timer(2.8, false)
	drop_timer.timeout.connect(func() -> void:
		StoryToast.show_room_poem(GameState.current_room_id, str(_boss_cfg.get("drop_trigger", "ch1_boss_drop")))
	)
	_refresh_gate_locks()


func _on_enemy_defeated(enemy_id: String, drop_item_id: String, drop_pos: Vector2) -> void:
	if enemy_id == "ch1_elite_stele_warden" or str(enemy_id).contains("elite_stele_warden"):
		_elite_boss_fight_active = false
		GameState.set_boss_fight_active(false)
	var mob_ref: Variant = _enemy_nodes_by_id.get(enemy_id, null)
	var was_exec: bool = (mob_ref != null and is_instance_valid(mob_ref) and bool(mob_ref.get("was_executed")))
	MasterySystem.add_mastery_to_equipped(4 if was_exec else 3)

	var cfg: Dictionary = _enemy_cfg_by_id.get(enemy_id, {}) as Dictionary
	var tier: String = str(cfg.get("tier", "common"))
	var drop_bonus: float = float(GameState.computed_stats.get("drop_rate", 0.0))
	var roll_count: int = 2 if was_exec else 1
	var energy_sum: int = 0
	var spawn_ids: Array[String] = []
	for g in (cfg.get("guaranteed_drops", []) as Array):
		spawn_ids.append(str(g))
	var first_clear: bool = (mob_ref != null and is_instance_valid(mob_ref) and bool(mob_ref.get("is_first_clear_kill")))
	if first_clear:
		for fc in (cfg.get("first_clear_drops", []) as Array):
			spawn_ids.append(str(fc))
	if was_exec and GameState.has_mechanic("execute_thresh_12_key_shard"):
		spawn_ids.append("key_iron")
		GameState.toast_requested.emit("朱砂绝墨·钥碎：处决爆出钥匙碎片（铁钥）")

	for _r in range(roll_count):
		var bundle: Dictionary = LootChestSystem.roll_enemy_loot(GameState.current_chapter_id, tier, drop_bonus)
		LootChestSystem.grant_loot_bundle(bundle, true, false)
		var energies: Dictionary = bundle.get("energies", {}) as Dictionary
		for k in energies.keys():
			energy_sum += int(energies[k])
		for cid in (bundle.get("chests", []) as Array):
			if not spawn_ids.has(str(cid)):
				spawn_ids.append(str(cid))
		for kid in (bundle.get("keys", []) as Array):
			if not spawn_ids.has(str(kid)):
				spawn_ids.append(str(kid))
		for iid in (bundle.get("items", []) as Array):
			spawn_ids.append(str(iid))

	if energy_sum > 0:
		if was_exec:
			GameState.toast_requested.emit("一笔绝墨双倍掉落 · 墨能 +%d" % energy_sum)
		else:
			GameState.toast_requested.emit("斩妖得墨能 +%d" % energy_sum)

	if spawn_ids.is_empty() and not drop_item_id.is_empty():
		spawn_ids.append(drop_item_id)
		if was_exec:
			spawn_ids.append(drop_item_id)

	var spread_offset: float = -10.0 * float(maxi(0, spawn_ids.size() - 1)) * 0.5
	_last_exec_loot_ids.clear()
	_pending_exec_pickups.clear()
	for i in range(spawn_ids.size()):
		_last_exec_loot_ids.append(spawn_ids[i])
		_spawn_loot_pickup(spawn_ids[i], drop_pos + Vector2(spread_offset + float(i) * 12.0, 0.0), was_exec, drop_pos)

	_enemy_alive_count = maxi(0, _enemy_alive_count - 1)
	if not _right_lock_enemy_id.is_empty() and enemy_id == _right_lock_enemy_id:
		_refresh_gate_locks()
		StoryToast.show_lamp_tip("断碑执事伏诛 · 右端雾门已开，前路直通断桥")


func _spawn_loot_pickup(drop_id: String, spawn_pos: Vector2, delayed: bool = false, origin: Vector2 = Vector2.INF) -> LootPickup:
	var item_def: Dictionary = DataLoader.get_item(drop_id)
	var world_id: String = ""
	if bool(item_def.get("is_unique", false)) or str(item_def.get("category", "")) == "blueprint" or drop_id == "ch1_torn_seal_strip":
		world_id = GameState.make_world_id("unique_drop", drop_id, GameState.current_room_id)
		if GameState.is_world_consumed(world_id):
			return null
	var pickup: LootPickup = LootPickup.new()
	pickup.z_index = 8
	var use_origin: Vector2 = origin if origin != Vector2.INF else spawn_pos
	pickup.setup(drop_id, spawn_pos, ground_y)
	pickup.set("world_id", world_id)
	if delayed:
		pickup.arm_delayed_spawn(EXEC_LOOT_FOUNTAIN_DELAY, use_origin)
		_pending_exec_pickups.append(pickup)
	add_child(pickup)
	return pickup


func on_execution_burst(target_pos: Vector2, exec_facing: int = 1, hint_ids: Array = []) -> void:
	# 延迟 0.2s 后的双倍战利品喷泉（真实发光粒子 + 物品图标弹跳散开）并释放延迟掉落物
	_last_exec_burst_pos = target_pos
	execution_fountain_count += 1
	for p in _pending_exec_pickups:
		if p != null and is_instance_valid(p):
			p.call("reveal_now")
	_pending_exec_pickups.clear()
	var ids: Array[String] = []
	for s in _last_exec_loot_ids:
		ids.append(str(s))
	if ids.is_empty():
		for s2 in hint_ids:
			ids.append(str(s2))
	_spawn_loot_fountain(target_pos, ids, exec_facing)


func _spawn_loot_fountain(target_pos: Vector2, ids: Array[String], exec_facing: int = 1) -> void:
	var fountain: Node2D = Node2D.new()
	fountain.name = "ExecutionLootFountain"
	fountain.global_position = target_pos + Vector2(0.0, -22.0)
	fountain.z_index = 22
	fountain.add_to_group("execution_loot_fountain")
	fountain.set_meta("item_ids", ids)
	add_child(fountain)

	# 1. 暖金/冷白战利品光柱（柔和径向渐染纹理，非硬边矩形）
	var pillar: Sprite2D = Sprite2D.new()
	pillar.name = "FountainLightPillar"
	pillar.texture = VfxTextures.get_radial_glow()
	var pmat: CanvasItemMaterial = CanvasItemMaterial.new()
	pmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	pillar.material = pmat
	pillar.position = Vector2(0.0, -28.0)
	pillar.scale = Vector2(0.55, 1.85)
	pillar.modulate = Color(0.92, 0.76, 0.44, 0.68)
	fountain.add_child(pillar)
	var ptw: Tween = pillar.create_tween()
	ptw.set_parallel(true)
	ptw.tween_property(pillar, "scale", Vector2(1.15, 2.5), 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ptw.tween_property(pillar, "modulate:a", 0.0, 0.52).set_delay(0.10)

	# 2. 向上喷涌的战利品光粒
	var motes: CPUParticles2D = CPUParticles2D.new()
	motes.name = "FountainLootParticles"
	motes.texture = VfxTextures.get_spark_dot()
	motes.amount = 30
	motes.lifetime = 0.58
	motes.one_shot = true
	motes.explosiveness = 0.90
	motes.spread = 60.0
	motes.direction = Vector2(0.0, -1.0)
	motes.gravity = Vector2(0.0, 230.0)
	motes.initial_velocity_min = 95.0
	motes.initial_velocity_max = 235.0
	motes.scale_amount_min = 1.2
	motes.scale_amount_max = 2.8
	motes.color = Color(0.95, 0.80, 0.48, 0.95)
	motes.position = Vector2(0.0, -4.0)
	fountain.add_child(motes)
	motes.emitting = true

	# 3. 双倍掉落物品图标从敌人位置向上弹跳散开
	var shown: int = mini(ids.size(), 8)
	for i in range(shown):
		var tex: Texture2D = IconLibrary.get_item_icon(ids[i])
		if tex == null:
			continue
		var icon: Sprite2D = Sprite2D.new()
		icon.name = "FountainItem_%d" % i
		icon.texture = tex
		var iw: float = maxf(1.0, float(tex.get_width()))
		var sc: float = 18.0 / iw
		icon.scale = Vector2(sc, sc)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var tx: float = side * (18.0 + float(i / 2) * 15.0) + float(exec_facing) * 6.0
		var ty: float = -36.0 - float(i % 3) * 10.0
		icon.position = Vector2(0.0, 0.0)
		icon.modulate = Color(1.0, 0.96, 0.88, 1.0)
		fountain.add_child(icon)
		var itw: Tween = icon.create_tween()
		itw.tween_property(icon, "position", Vector2(tx, ty), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		itw.tween_property(icon, "position", Vector2(tx * 1.25, 8.0), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		itw.parallel().tween_property(icon, "modulate:a", 0.0, 0.22).set_delay(0.26)
		itw.tween_callback(icon.queue_free)

	var cleanup: SceneTreeTimer = get_tree().create_timer(0.95, false)
	cleanup.timeout.connect(Callable(fountain, "queue_free"), CONNECT_ONE_SHOT)


func _is_right_gate_locked() -> bool:
	if _right_lock_enemy_id.is_empty():
		return false
	return not GameState.is_enemy_defeated(_right_lock_enemy_id)


func _is_left_gate_locked() -> bool:
	return _boss_fight_active


func _build_mist_gates() -> void:
	var left_id: String = str(room_data.get("left_room", ""))
	if not left_id.is_empty():
		var left_room: Dictionary = DataLoader.get_room(left_id)
		_left_gate = MistGate.new()
		_left_gate.name = "MistGateLeft"
		_left_gate.z_index = 14
		_left_gate.setup("left", str(left_room.get("name", left_id)).split(" · ")[0], Vector2(0.0, ground_y))
		add_child(_left_gate)

	var right_id: String = str(room_data.get("right_room", ""))
	if not right_id.is_empty():
		var right_room: Dictionary = DataLoader.get_room(right_id)
		_right_gate = MistGate.new()
		_right_gate.name = "MistGateRight"
		_right_gate.z_index = 14
		_right_gate.setup("right", str(right_room.get("name", right_id)).split(" · ")[0], Vector2(room_width, ground_y))
		add_child(_right_gate)

	_refresh_gate_locks()


func _refresh_gate_locks() -> void:
	if _left_gate != null:
		_left_gate.visible = not _is_left_gate_locked()
	if _right_gate != null:
		_right_gate.visible = not _is_right_gate_locked()


func _build_hud_and_menus() -> void:
	_build_hud_core()
	_build_menu_panels_a()
	_build_menu_panels_b()


func _build_hud_core() -> void:
	hud = GameHud.new()
	hud.name = "GameHud"
	add_child(hud)
	hud.set_room_info(str(room_data.get("name", "荒灯亭")), bool(room_data.get("is_hub", false)))
	hud.set_minimap_blocker(Callable(self, "is_minimap_blocked"))


func _build_menu_panels_a() -> void:
	inventory_panel = INVENTORY_PANEL_SCENE.instantiate() as InventoryPanel
	inventory_panel.name = "InventoryPanel"
	inventory_panel.lore_review_requested.connect(_on_inventory_lore_review)
	add_child(inventory_panel)

	skill_board_panel = SKILL_BOARD_PANEL_SCENE.instantiate() as SkillBoardPanel
	skill_board_panel.name = "SkillBoardPanel"
	add_child(skill_board_panel)

	if shrine_lamp != null:
		shrine_menu = SHRINE_LAMP_MENU_SCENE.instantiate() as ShrineLampMenu
		shrine_menu.name = "ShrineLampMenu"
		shrine_menu.rest_triggered.connect(func() -> void:
			if shrine_lamp != null:
				shrine_lamp.pulse_rest_glow()
		)
		shrine_menu.settings_requested.connect(func() -> void:
			if shrine_menu != null and shrine_menu.is_open():
				shrine_menu.close_menu()
			if hud != null and not hud.is_pause_open():
				hud.toggle_pause()
		)
		add_child(shrine_menu)


func _build_menu_panels_b() -> void:
	lore_panel = LorePanel.new()
	lore_panel.name = "LorePanel"
	add_child(lore_panel)

	smith_menu = SmithMenu.new()
	smith_menu.name = "SmithMenu"
	add_child(smith_menu)

	chest_reward_popup = ChestRewardPopup.new()
	chest_reward_popup.name = "ChestRewardPopup"
	add_child(chest_reward_popup)

	musician_dialog = MusicianDialog.new()
	musician_dialog.name = "MusicianDialog"
	musician_dialog.lore_review_requested.connect(_on_musician_lore_review)
	add_child(musician_dialog)

	if OS.is_debug_build():
		debug_panel = DEBUG_PANEL_SCENE.instantiate() as DebugConsole
		debug_panel.name = "DebugPanel"
		add_child(debug_panel)


func _build_save_menu() -> void:
	if save_menu != null:
		return
	save_menu = SaveMenuPanel.new()
	save_menu.name = "SaveMenuPanel"
	save_menu.game_loaded.connect(_on_save_menu_game_loaded)
	add_child(save_menu)
	if hud != null:
		hud.call("set_save_menu", save_menu)
	if shrine_menu != null:
		shrine_menu.call("set_save_menu", save_menu)


func _build_skill_wheel_overlay() -> void:
	if skill_wheel_overlay != null:
		return
	skill_wheel_overlay = SkillWheelOverlay.new()
	skill_wheel_overlay.name = "SkillWheelLayer"
	skill_wheel_overlay.set_player_ref(player)
	add_child(skill_wheel_overlay)
	if GameState.skill_wheel_active:
		skill_wheel_overlay.call("_on_wheel_changed", true)


## V9.1 小地图自动隐藏条件：任意全屏/模态 UI、技能轮盘时停、处决/标题演出、场景过渡
func is_minimap_blocked() -> bool:
	if is_any_modal_open():
		return true
	if GameState.skill_wheel_active:
		return true
	if GameState.execution_active:
		return true
	if SceneRouter.is_transitioning:
		return true
	var ov: Node = get_node_or_null("/root/InkExecutionOverlay")
	if ov != null:
		if bool(ov.call("is_execution_active")) or bool(ov.call("is_title_reveal_active")):
			return true
	return false


func is_any_modal_open() -> bool:
	if hud != null and hud.is_pause_open():
		return true
	if inventory_panel != null and inventory_panel.is_open():
		return true
	if skill_board_panel != null and skill_board_panel.is_open():
		return true
	if shrine_menu != null and shrine_menu.is_open():
		return true
	if smith_menu != null and smith_menu.is_open():
		return true
	if musician_dialog != null and musician_dialog.is_open():
		return true
	if lore_panel != null and lore_panel.is_open():
		return true
	if debug_panel != null and debug_panel.is_open():
		return true
	if save_menu != null and save_menu.is_open():
		return true
	return false


func _close_all_modals() -> void:
	if inventory_panel != null and inventory_panel.is_open():
		inventory_panel.close_panel()
	if skill_board_panel != null and skill_board_panel.is_open():
		skill_board_panel.close_panel()
	if shrine_menu != null and shrine_menu.is_open():
		shrine_menu.close_menu()
	if smith_menu != null and smith_menu.is_open():
		smith_menu.close_menu()
	if musician_dialog != null and musician_dialog.is_open():
		musician_dialog.close_dialog()
	if lore_panel != null and lore_panel.is_open():
		lore_panel.close_panel()
	if debug_panel != null and debug_panel.is_open():
		debug_panel.close_panel()
	if save_menu != null and save_menu.is_open():
		save_menu.close_menu()
	if hud != null and hud.is_pause_open():
		hud.toggle_pause()


func handle_modal_input(event: InputEvent) -> void:
	if SceneRouter.is_transitioning or event.is_echo():
		return
	# 按键重绑监听态：全部输入交由 InputConfigSystem 捕获（Esc/B 取消不误关面板）
	if InputConfigSystem.is_listening():
		return
	# V8.3 时停轮盘期间：除暂停外，全部输入交由 Player 轮盘消费（I/K/B/↑ 等不得误开背包/灵盘/交互）
	if GameState.skill_wheel_active and not event.is_action_pressed("pause"):
		return

	# 手柄 LB/RB：切换当前模态面板的页签（设置/行囊/五墨灵盘/引魂灯）
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and (int(jb.button_index) == JOY_BUTTON_LEFT_SHOULDER or int(jb.button_index) == JOY_BUTTON_RIGHT_SHOULDER):
			var dir: int = -1 if int(jb.button_index) == JOY_BUTTON_LEFT_SHOULDER else 1
			if _cycle_open_modal_tab(dir):
				get_viewport().set_input_as_handled()
			return

	if OS.is_debug_build() and event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and kev.keycode == KEY_F1 and debug_panel != null:
			var was_dbg_open: bool = debug_panel.is_open()
			_close_all_modals()
			if not was_dbg_open:
				debug_panel.open_panel()
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("pause"):
		if debug_panel != null and debug_panel.is_open():
			debug_panel.close_panel()
		elif inventory_panel != null and inventory_panel.is_open():
			inventory_panel.close_panel()
		elif skill_board_panel != null and skill_board_panel.is_open():
			skill_board_panel.close_panel()
		elif shrine_menu != null and shrine_menu.is_open():
			shrine_menu.close_menu()
		elif smith_menu != null and smith_menu.is_open():
			smith_menu.close_menu()
		elif musician_dialog != null and musician_dialog.is_open():
			musician_dialog.close_dialog()
		elif lore_panel != null and lore_panel.is_open():
			lore_panel.close_panel()
		elif save_menu != null and save_menu.is_open():
			save_menu.close_menu()
		elif hud != null:
			hud.toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("open_inventory"):
		if hud != null and hud.is_pause_open():
			return
		var was_open: bool = inventory_panel != null and inventory_panel.is_open()
		_close_all_modals()
		if not was_open and inventory_panel != null:
			inventory_panel.open_panel()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("open_skill_board"):
		if hud != null and hud.is_pause_open():
			return
		var was_open2: bool = skill_board_panel != null and skill_board_panel.is_open()
		_close_all_modals()
		if not was_open2 and skill_board_panel != null:
			skill_board_panel.open_panel()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		# 手柄 B / 非 pause 绑定的返回键：关闭当前最上层模态（无模态时不拦截，保留 B=闪避）
		if _close_top_modal_if_any():
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		if shrine_menu != null and shrine_menu.is_open():
			# 手柄 D-Up 同时映射 interact 与内置 ui_up：在灯菜单内优先作为焦点导航，不误关面板
			if event is InputEventJoypadButton or event.is_action_pressed("ui_up"):
				return
			shrine_menu.close_menu()
			get_viewport().set_input_as_handled()
			return
		if is_any_modal_open():
			return
		for wp in paired_warp_points:
			if wp != null and is_instance_valid(wp) and wp.try_interact():
				get_viewport().set_input_as_handled()
				return
		for m in room_mechanics:
			if m != null and is_instance_valid(m) and m.try_interact():
				get_viewport().set_input_as_handled()
				return
		for pt in room_portals:
			if pt != null and is_instance_valid(pt) and pt.try_enter():
				get_viewport().set_input_as_handled()
				return
		if boss_checkpoint_lamp != null and boss_checkpoint_lamp.try_interact():
			get_viewport().set_input_as_handled()
			return
		if ferry_trial_beacon != null and ferry_trial_beacon.try_interact():
			get_viewport().set_input_as_handled()
			return
		for npc in npcs:
			if npc.try_interact():
				get_viewport().set_input_as_handled()
				return
		for tab in lore_tablets:
			if tab.try_collect():
				get_viewport().set_input_as_handled()
				return
		if chapter_gate != null and chapter_gate.try_interact():
			get_viewport().set_input_as_handled()
			return
		if sword_in_stone != null and sword_in_stone.try_draw():
			get_viewport().set_input_as_handled()
			return
		for sc in skill_scrolls:
			if sc.try_collect():
				get_viewport().set_input_as_handled()
				return
		for nb in notice_boards:
			if nb.try_read():
				get_viewport().set_input_as_handled()
				return
		for ch in chests:
			if ch.try_open():
				get_viewport().set_input_as_handled()
				return
		if shrine_lamp != null and shrine_lamp.is_player_near() and shrine_menu != null:
			GameState.unlock_teleport(GameState.current_room_id)
			GameState.light_current_lamp()
			shrine_menu.open_menu("rest")
			get_viewport().set_input_as_handled()
			return
		if player != null and player.try_execute_nearby():
			get_viewport().set_input_as_handled()
			return


func _cycle_open_modal_tab(dir: int) -> bool:
	if hud != null and hud.is_pause_open():
		hud.cycle_settings_tab(dir)
		return true
	if inventory_panel != null and inventory_panel.is_open():
		inventory_panel.cycle_tab(dir)
		return true
	if skill_board_panel != null and skill_board_panel.is_open():
		skill_board_panel.cycle_tab(dir)
		return true
	if shrine_menu != null and shrine_menu.is_open():
		shrine_menu.cycle_tab(dir)
		return true
	if smith_menu != null and smith_menu.is_open():
		smith_menu.cycle_tab(dir)
		return true
	return false


func _close_top_modal_if_any() -> bool:
	if save_menu != null and save_menu.is_open():
		save_menu.close_menu()
		return true
	if debug_panel != null and debug_panel.is_open():
		debug_panel.close_panel()
		return true
	if inventory_panel != null and inventory_panel.is_open():
		inventory_panel.close_panel()
		return true
	if skill_board_panel != null and skill_board_panel.is_open():
		skill_board_panel.close_panel()
		return true
	if shrine_menu != null and shrine_menu.is_open():
		shrine_menu.close_menu()
		return true
	if smith_menu != null and smith_menu.is_open():
		smith_menu.close_menu()
		return true
	if musician_dialog != null and musician_dialog.is_open():
		musician_dialog.close_dialog()
		return true
	if lore_panel != null and lore_panel.is_open():
		lore_panel.close_panel()
		return true
	if hud != null and hud.is_pause_open():
		hud.toggle_pause()
		return true
	return false


func add_camera_trauma(amount: float) -> void:
	camera_trauma = clampf(camera_trauma + clampf(amount, 0.0, 1.0), 0.0, 1.0)


func get_camera_trauma() -> float:
	return camera_trauma


func trigger_micro_zoom(amount: float = 1.05) -> void:
	_on_micro_zoom_requested(amount)


func _on_micro_zoom_requested(amount: float) -> void:
	if amount <= 1.0005:
		camera_zoom_target = 1.0
		if camera_zoom_current > 1.0005:
			micro_zoom_phase = 2
			micro_zoom_timer = 0.0
		else:
			micro_zoom_phase = 0
			camera_zoom_current = 1.0
			_apply_camera_zoom()
		return
	camera_zoom_target = clampf(amount, 1.0, MICRO_ZOOM_MAX)
	micro_zoom_phase = 1
	micro_zoom_timer = 0.0
	micro_zoom_count += 1


func _apply_camera_zoom() -> void:
	if _camera == null:
		return
	_camera.zoom = Vector2(camera_zoom_current, camera_zoom_current)


func _update_micro_zoom(rdt: float) -> void:
	if micro_zoom_phase == 0:
		if camera_zoom_current != 1.0 or camera_zoom_target != 1.0:
			camera_zoom_current = 1.0
			camera_zoom_target = 1.0
			_apply_camera_zoom()
		return
	micro_zoom_timer += rdt
	if micro_zoom_phase == 1:
		var p: float = clampf(micro_zoom_timer / MICRO_ZOOM_IN_TIME, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - p, 3.0)
		camera_zoom_current = lerpf(1.0, camera_zoom_target, e)
		if p >= 1.0:
			micro_zoom_phase = 2
			micro_zoom_timer = 0.0
	else:
		var p2: float = clampf(micro_zoom_timer / MICRO_ZOOM_OUT_TIME, 0.0, 1.0)
		var e2: float = 1.0 - pow(1.0 - p2, 3.0)
		var amp: float = camera_zoom_target - 1.0
		# 弹性回位：先轻微过冲再严格收敛 1.0
		camera_zoom_current = maxf(1.0, lerpf(camera_zoom_target, 1.0, e2) + amp * 0.12 * sin(p2 * PI) * (1.0 - p2))
		if p2 >= 1.0:
			micro_zoom_phase = 0
			micro_zoom_timer = 0.0
			camera_zoom_current = 1.0
			camera_zoom_target = 1.0
			_apply_camera_zoom()
			return
	_apply_camera_zoom()


func get_camera_juice_state() -> Dictionary:
	return {
		"trauma": camera_trauma,
		"shake_offset": camera_shake_offset,
		"zoom_current": camera_zoom_current,
		"zoom_target": camera_zoom_target,
		"micro_zoom_phase": micro_zoom_phase,
		"micro_zoom_count": micro_zoom_count,
	}


func _update_camera_juice(delta: float) -> void:
	if _camera == null:
		return
	# 真实时间推进：hitstop / 慢动作期间（time_scale≈0.04）震屏与微推镜继续咬合推进
	var ts: float = Engine.time_scale
	var rdt: float = delta / maxf(0.05, ts) if ts < 0.95 else delta
	_trauma_time += rdt
	if camera_trauma > 0.0:
		camera_trauma = maxf(0.0, camera_trauma - TRAUMA_DECAY_PER_SEC * rdt)
	var t2: float = camera_trauma * camera_trauma
	if t2 > 0.0001 and _trauma_noise != null:
		var n1: float = _trauma_noise.get_noise_2d(_trauma_time * TRAUMA_NOISE_FREQ, 0.0)
		var n2: float = _trauma_noise.get_noise_2d(0.0, _trauma_time * TRAUMA_NOISE_FREQ + 137.0)
		var off: Vector2 = Vector2(n1, n2 * 0.85) * TRAUMA_MAX_OFFSET_PX * t2
		off += _shake_dir * TRAUMA_MAX_OFFSET_PX * 0.22 * t2
		camera_shake_offset = Vector2(round(off.x), round(off.y))
	else:
		camera_shake_offset = Vector2.ZERO
	_camera.offset = camera_shake_offset
	_update_micro_zoom(rdt)


func _lamp_exposure(source: Node2D) -> float:
	if not is_instance_valid(source) or not source.is_visible_in_tree():
		return 0.0
	var offset := source.global_position - player.global_position
	return clampf(offset.x / 20.0, -1.0, 1.0) * (1.0 - smoothstep(32.0, 133.0, offset.length()))


func _process(delta: float) -> void:
	if not _room_build_complete:
		return
	if is_large_map and player != null and _camera != null:
		_camera.position = _compute_camera_target()

	_update_camera_juice(delta)

	if player == null:
		return

	var exposure := _lamp_exposure(shrine_lamp) + _lamp_exposure(boss_checkpoint_lamp)
	for point in paired_warp_points:
		if is_instance_valid(point) and point.unlocked:
			exposure += _lamp_exposure(point)
	player.set_lamp_exposure(clampf(exposure, -1.0, 1.0))

	var modal_open: bool = is_any_modal_open()
	# Boss 战接战：踏入战区或 Boss 被唤醒后进入严格禁存状态
	if active_boss != null and _boss_fight_active:
		if GameState.is_boss_fight_active():
			_boss_engaged = true
		elif not _boss_engaged and player.global_position.x >= _boss_engage_x:
			engage_boss()
	# 断碑执事（精英 Boss）接战检测
	var elite_ref: Variant = _enemy_nodes_by_id.get("ch1_elite_stele_warden", null)
	if elite_ref != null and is_instance_valid(elite_ref):
		var ep: Node2D = elite_ref as Node2D
		if player != null and (absf(player.global_position.x - ep.global_position.x) <= 235.0 or (bool(elite_ref.get("_alerted")) and absf(player.global_position.x - ep.global_position.x) <= 360.0)):
			if not _elite_boss_fight_active:
				_elite_boss_fight_active = true
				GameState.set_boss_fight_active(true)
				StoryToast.show_notice("断碑执事横碑拦路 · 劫战未歇不可落灯！", Color(0.92, 0.36, 0.26, 1.0))
	var combat_now: bool = GameState.is_boss_fight_active() or _enemy_alive_count > 0
	GameState.combat_active = combat_now

	for npc in npcs:
		var ndist: float = absf(player.global_position.x - npc.global_position.x)
		npc.set_player_near(ndist <= NpcActor.INTERACT_RADIUS and not modal_open)

	for tab in lore_tablets:
		var tdist: float = absf(player.global_position.x - tab.global_position.x)
		tab.set_player_near(tdist <= LoreTablet.INTERACT_RADIUS and not modal_open)

	for wp in paired_warp_points:
		if wp == null or not is_instance_valid(wp):
			continue
		var wdist: float = absf(player.global_position.x - wp.global_position.x)
		wp.set_player_near(wdist <= PairedWarpPoint.INTERACT_RADIUS and not modal_open)

	for m in room_mechanics:
		if m == null or not is_instance_valid(m):
			continue
		var mdist: float = absf(player.global_position.x - m.global_position.x)
		m.set_player_near(mdist <= m.get_interact_radius() and not modal_open)

	for pt in room_portals:
		if pt == null or not is_instance_valid(pt):
			continue
		var pdist: float = absf(player.global_position.x - pt.global_position.x)
		pt.set_player_near(pdist <= RoomExitPortal.INTERACT_RADIUS and not modal_open)

	if chapter_gate != null:
		var cdist: float = absf(player.global_position.x - chapter_gate.global_position.x)
		chapter_gate.set_player_near(cdist <= ChapterGate.INTERACT_RADIUS and not modal_open)

	if shrine_lamp != null:
		var near: bool = absf(player.global_position.x - shrine_lamp.global_position.x) <= ShrineLamp.INTERACT_RADIUS
		shrine_lamp.set_player_near(near and not modal_open)

	if boss_checkpoint_lamp != null:
		var bnear: bool = absf(player.global_position.x - boss_checkpoint_lamp.global_position.x) <= BossCheckpointLamp.INTERACT_RADIUS
		boss_checkpoint_lamp.set_player_near(bnear and not modal_open)

	if ferry_trial_beacon != null and is_instance_valid(ferry_trial_beacon):
		var fnear: bool = absf(player.global_position.x - ferry_trial_beacon.global_position.x) <= FerryTrialBeacon.INTERACT_RADIUS
		ferry_trial_beacon.set_player_near(fnear and not modal_open)

	if sword_in_stone != null:
		var sdist: float = absf(player.global_position.x - sword_in_stone.global_position.x)
		sword_in_stone.set_player_near(sdist <= SwordInStone.INTERACT_RADIUS and not modal_open)

	for sc in skill_scrolls:
		var scdist: float = player.global_position.distance_to(sc.global_position)
		sc.set_player_near(scdist <= SkillScrollProp.INTERACT_RADIUS and not modal_open)

	for bw in breakable_walls:
		var bwdist: float = absf(player.global_position.x - bw.global_position.x)
		bw.set_player_near(bwdist <= BreakableWall.HINT_RADIUS and not modal_open)

	for nb in notice_boards:
		var ndist: float = absf(player.global_position.x - nb.global_position.x)
		nb.set_player_near(ndist <= NoticeBoard.INTERACT_RADIUS and not modal_open)

	for ch in chests:
		var dist: float = player.global_position.distance_to(ch.global_position)
		ch.set_player_near(dist <= TreasureChest.INTERACT_RADIUS and not modal_open)

	if _transition_armed and not SceneRouter.is_transitioning and not modal_open:
		var left_id: String = str(room_data.get("left_room", ""))
		var right_id: String = str(room_data.get("right_room", ""))
		if not left_id.is_empty() and not _is_left_gate_locked() and player.global_position.x <= 18.0:
			_transition_armed = false
			SceneRouter.go_to_room(left_id, "from_right")
		elif not right_id.is_empty() and not _is_right_gate_locked() and player.global_position.x >= room_width - 18.0:
			_transition_armed = false
			SceneRouter.go_to_room(right_id, "from_left")
		elif not right_id.is_empty() and _is_right_gate_locked() and player.global_position.x >= room_width - 28.0:
			player.global_position.x = room_width - 30.0
			StoryToast.show_notice("雾门未开：需先击败守关精英「断碑执事」")


func _on_screen_shake_requested(strength: float, direction: Vector2) -> void:
	# 普通/方向性震屏接口保持兼容：strength 映射为 trauma 累加（平方衰减偏移）
	_shake_strength = maxf(_shake_strength, strength)
	_shake_dir = direction.normalized() if direction.length() > 0.01 else Vector2.RIGHT
	add_camera_trauma(clampf(strength / 7.5, 0.15, 1.0))
