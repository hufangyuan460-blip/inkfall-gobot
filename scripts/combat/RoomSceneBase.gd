extends Node2D
class_name RoomSceneBase
## 《墨劫》统一房间与立体大地图基类（V2 升级版）：
## - 支持单屏主城与 3~4 屏宽（1600~2000px）真 4 层视差大地图（远山0.15 / 中景0.45 / 主层1.0 / 前景1.25）；
## - 完整支持模块化高低石台/竹木栈道、PointLight2D 暖灯笼、隐藏高台宝箱、迷雾门渐变区与平滑跟随相机；
## - 保留全部既有打击感、引魂灯休整/十景直达与防输入粘滞契约。

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/Player.tscn")
const TEST_MOB_SCENE: PackedScene = preload("res://scenes/enemies/TestMob.tscn")

var room_data: Dictionary = {}
var ground_y: float = 230.0
var room_width: float = 480.0
var camera_top: float = 0.0
var is_large_map: bool = false
var player: Player = null
var shrine_lamp: ShrineLamp = null
var hud: GameHud = null
var chests: Array[TreasureChest] = []

var _camera: Camera2D
var _shake_strength: float = 0.0
var _shake_dir: Vector2 = Vector2.RIGHT
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _shrine_menu_layer: CanvasLayer = null
var _shrine_menu_root: ColorRect = null
var _teleport_panel: PanelContainer = null
var _shrine_main_panel: PanelContainer = null
var _transition_armed: bool = false


func _ready() -> void:
	_rng.randomize()
	var rid: String = GameState.current_room_id
	room_data = DataLoader.get_room(rid)
	if room_data.is_empty():
		room_data = DataLoader.get_room(DataLoader.get_default_hub_id())
		GameState.current_room_id = str(room_data.get("id", "camp_temple"))

	ground_y = float(room_data.get("ground_y", 230.0))
	room_width = float(room_data.get("width", 480.0))
	camera_top = float(room_data.get("camera_top", 0.0))
	is_large_map = room_width > 520.0

	_build_camera()
	ParallaxMapBuilder.build_room_environment(self, room_data)
	_build_collision_bounds()
	_build_shrine_lamp_if_needed()
	_build_chests()
	_spawn_player()
	_snap_camera_to_player()
	_spawn_enemies()
	_build_mist_gates()
	_build_hud_and_shrine_menu()

	AudioManager.play_bgm(str(room_data.get("bgm", "camp")))
	GameState.screen_shake_requested.connect(_on_screen_shake_requested)

	var arm_timer: SceneTreeTimer = get_tree().create_timer(0.28, false)
	arm_timer.timeout.connect(func() -> void:
		_transition_armed = true
	)


func _exit_tree() -> void:
	if GameState.screen_shake_requested.is_connected(_on_screen_shake_requested):
		GameState.screen_shake_requested.disconnect(_on_screen_shake_requested)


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

	# 连续地面碰撞（顶边精确落在 ground_y = 230）
	var floor_col: CollisionShape2D = CollisionShape2D.new()
	var floor_shape: RectangleShape2D = RectangleShape2D.new()
	floor_shape.size = Vector2(room_width + 120.0, 40.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector2(room_width * 0.5, ground_y + 20.0)
	world.add_child(floor_col)

	if str(room_data.get("left_room", "")).is_empty():
		var left_wall: CollisionShape2D = CollisionShape2D.new()
		var lw_shape: RectangleShape2D = RectangleShape2D.new()
		lw_shape.size = Vector2(20.0, 420.0)
		left_wall.shape = lw_shape
		left_wall.position = Vector2(8.0, 100.0)
		world.add_child(left_wall)

	if str(room_data.get("right_room", "")).is_empty():
		var right_wall: CollisionShape2D = CollisionShape2D.new()
		var rw_shape: RectangleShape2D = RectangleShape2D.new()
		rw_shape.size = Vector2(20.0, 420.0)
		right_wall.shape = rw_shape
		right_wall.position = Vector2(room_width - 8.0, 100.0)
		world.add_child(right_wall)


func _build_shrine_lamp_if_needed() -> void:
	if not bool(room_data.get("has_shrine_lamp", false)):
		return
	shrine_lamp = ShrineLamp.new()
	shrine_lamp.name = "ShrineLamp"
	shrine_lamp.position = Vector2(float(room_data.get("shrine_lamp_x", 244.0)), ground_y)
	shrine_lamp.z_index = 2
	add_child(shrine_lamp)


func _build_chests() -> void:
	chests.clear()
	var list: Array = room_data.get("chests", [])
	for entry in list:
		if typeof(entry) != TYPE_DICTIONARY:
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
	player.position = Vector2(spawn_x, ground_y)
	add_child(player)
	if GameState.pending_spawn_key == "from_right":
		player.set_facing(-1)
	else:
		player.set_facing(1)


func _spawn_enemies() -> void:
	var enemies: Array = room_data.get("enemies", [])
	for entry in enemies:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var cfg: Dictionary = entry as Dictionary
		var eid: String = str(cfg.get("id", ""))
		if GameState.is_enemy_defeated(eid):
			continue
		var mob: TestMob = TEST_MOB_SCENE.instantiate() as TestMob
		mob.name = "Enemy_%s" % eid
		mob.z_index = 9
		mob.configure(cfg, ground_y)
		mob.defeated.connect(_on_enemy_defeated)
		add_child(mob)


func _on_enemy_defeated(_enemy_id: String, drop_item_id: String, drop_pos: Vector2) -> void:
	if drop_item_id.is_empty():
		return
	var pickup: LootPickup = LootPickup.new()
	pickup.z_index = 8
	pickup.setup(drop_item_id, drop_pos, ground_y)
	add_child(pickup)


func _build_mist_gates() -> void:
	var left_id: String = str(room_data.get("left_room", ""))
	if not left_id.is_empty():
		var left_room: Dictionary = DataLoader.get_room(left_id)
		var gate_l: MistGate = MistGate.new()
		gate_l.name = "MistGateLeft"
		gate_l.z_index = 14
		gate_l.setup("left", str(left_room.get("name", left_id)).split(" · ")[0], Vector2(0.0, ground_y))
		add_child(gate_l)

	var right_id: String = str(room_data.get("right_room", ""))
	if not right_id.is_empty():
		var right_room: Dictionary = DataLoader.get_room(right_id)
		var gate_r: MistGate = MistGate.new()
		gate_r.name = "MistGateRight"
		gate_r.z_index = 14
		gate_r.setup("right", str(right_room.get("name", right_id)).split(" · ")[0], Vector2(room_width, ground_y))
		add_child(gate_r)


func _build_hud_and_shrine_menu() -> void:
	hud = GameHud.new()
	hud.name = "GameHud"
	add_child(hud)
	hud.set_room_info(str(room_data.get("name", "栖云观")), bool(room_data.get("is_hub", false)))

	if shrine_lamp == null:
		return
	_shrine_menu_layer = CanvasLayer.new()
	_shrine_menu_layer.name = "ShrineMenuLayer"
	_shrine_menu_layer.layer = 50
	add_child(_shrine_menu_layer)

	_shrine_menu_root = ColorRect.new()
	_shrine_menu_root.visible = false
	_shrine_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shrine_menu_root.color = Color(0.03, 0.04, 0.05, 0.56)
	_shrine_menu_layer.add_child(_shrine_menu_root)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shrine_menu_root.add_child(center)

	_shrine_main_panel = PanelContainer.new()
	_shrine_main_panel.custom_minimum_size = Vector2(146, 102)
	center.add_child(_shrine_main_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_shrine_main_panel.add_child(vbox)

	var header: Label = Label.new()
	header.text = "引魂灯 · 栖云观"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 10)
	vbox.add_child(header)

	var btn_rest: Button = Button.new()
	btn_rest.text = "休整存盘（回血并重置妖邪）"
	btn_rest.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_equip", 0.04)
		GameState.rest_at_shrine()
		if shrine_lamp != null:
			shrine_lamp.pulse_rest_glow()
		_close_shrine_menu()
	)
	vbox.add_child(btn_rest)

	var btn_depart: Button = Button.new()
	btn_depart.text = "启程 · 十景直达"
	btn_depart.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.04)
		_shrine_main_panel.visible = false
		_teleport_panel.visible = true
	)
	vbox.add_child(btn_depart)

	var btn_close: Button = Button.new()
	btn_close.text = "离开 [E / Esc]"
	btn_close.pressed.connect(_close_shrine_menu)
	vbox.add_child(btn_close)

	_teleport_panel = PanelContainer.new()
	_teleport_panel.visible = false
	_teleport_panel.custom_minimum_size = Vector2(236, 152)
	center.add_child(_teleport_panel)

	var tvbox: VBoxContainer = VBoxContainer.new()
	tvbox.add_theme_constant_override("separation", 4)
	_teleport_panel.add_child(tvbox)

	var theader: Label = Label.new()
	theader.text = "启程 · 选择章节景致（10 景）"
	theader.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	theader.add_theme_font_size_override("font_size", 9)
	tvbox.add_child(theader)

	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 4)
	tvbox.add_child(grid)

	for r in DataLoader.get_all_rooms():
		var rid: String = str(r.get("id", ""))
		var rname: String = str(r.get("name", rid)).split(" · ")[0]
		var btn: Button = Button.new()
		btn.text = rname
		btn.custom_minimum_size = Vector2(104, 18)
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_equip", 0.04)
			_close_shrine_menu()
			if rid == GameState.current_room_id:
				GameState.toast_requested.emit("当前已在「%s」" % rname)
			else:
				SceneRouter.go_to_room(rid, "default")
		)
		grid.add_child(btn)

	var btn_back: Button = Button.new()
	btn_back.text = "返回"
	btn_back.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.04)
		_teleport_panel.visible = false
		_shrine_main_panel.visible = true
	)
	tvbox.add_child(btn_back)


func _open_shrine_menu() -> void:
	if _shrine_menu_root == null or _shrine_menu_root.visible:
		return
	AudioManager.play_sfx("ui_click", 0.04)
	_shrine_menu_root.visible = true
	_shrine_main_panel.visible = true
	_teleport_panel.visible = false
	if player != null:
		player.controls_enabled = false
		player.clear_all_inputs()


func _close_shrine_menu() -> void:
	if _shrine_menu_root == null or not _shrine_menu_root.visible:
		return
	AudioManager.play_sfx("ui_click", 0.04)
	_shrine_menu_root.visible = false
	if player != null:
		player.controls_enabled = true


func _is_shrine_menu_open() -> bool:
	return _shrine_menu_root != null and _shrine_menu_root.visible


func _unhandled_input(event: InputEvent) -> void:
	if SceneRouter.is_transitioning:
		return
	if event.is_action_pressed("pause") and not event.is_echo():
		if _is_shrine_menu_open():
			_close_shrine_menu()
			return
		hud.toggle_pause()
		return

	if hud.is_pause_open():
		return

	if event.is_action_pressed("interact") and not event.is_echo():
		if _is_shrine_menu_open():
			_close_shrine_menu()
			return
		# 优先尝试开启身旁宝箱
		for ch in chests:
			if ch.try_open():
				return
		if shrine_lamp != null and shrine_lamp.is_player_near():
			_open_shrine_menu()


func _process(delta: float) -> void:
	if is_large_map and player != null and _camera != null:
		_camera.position = _compute_camera_target()

	if _shake_strength > 0.05:
		var jitter: Vector2 = Vector2(
			_rng.randf_range(-1.0, 1.0),
			_rng.randf_range(-0.7, 0.7),
		)
		_camera.offset = (_shake_dir * 0.55 + jitter * 0.45) * _shake_strength
		_shake_strength = move_toward(_shake_strength, 0.0, 26.0 * delta)
	else:
		_camera.offset = Vector2.ZERO

	if player == null:
		return

	if shrine_lamp != null:
		var near: bool = absf(player.global_position.x - shrine_lamp.global_position.x) <= ShrineLamp.INTERACT_RADIUS
		shrine_lamp.set_player_near(near and not _is_shrine_menu_open())

	for ch in chests:
		var dist: float = player.global_position.distance_to(ch.global_position)
		ch.set_player_near(dist <= TreasureChest.INTERACT_RADIUS and not _is_shrine_menu_open())

	if _transition_armed and not SceneRouter.is_transitioning and not _is_shrine_menu_open():
		var left_id: String = str(room_data.get("left_room", ""))
		var right_id: String = str(room_data.get("right_room", ""))
		if not left_id.is_empty() and player.global_position.x <= 18.0:
			_transition_armed = false
			SceneRouter.go_to_room(left_id, "from_right")
		elif not right_id.is_empty() and player.global_position.x >= room_width - 18.0:
			_transition_armed = false
			SceneRouter.go_to_room(right_id, "from_left")


func _on_screen_shake_requested(strength: float, direction: Vector2) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_dir = direction.normalized() if direction.length() > 0.01 else Vector2.RIGHT
