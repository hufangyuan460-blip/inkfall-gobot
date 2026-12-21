extends SceneTree
## V7.2/V8 回归：守桥人·墨蛟韧性破防后不可被持续攻击无限刷新硬直；起身后回满韧性 + 1.5s 削韧免疫并转入反击起手；
## 同时校验 Boss 血条文案在五位数血量下完整不裁切。
## 运行：godot --headless --path . --script res://tests/verify_v7_2_mojia_stagger.gd

const ST_STAGGER: int = 4
const ST_DEAD: int = 5

var _failures: Array[String] = []
var gs: Node = null
var dl: Node = null


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	call_deferred("_run_all")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _open_room(room_id: String) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var st: Node = (load("res://scenes/stages/StageScene.tscn") as PackedScene).instantiate()
	root.add_child(st)
	await _frames(3)
	return st


func _run_all() -> void:
	gs = root.get_node("GameState")
	dl = root.get_node("DataLoader")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")

	var room: Node = await _open_room("ch1_04")
	var boss: Node = room.get("active_boss") as Node
	_check(boss != null and str(boss.get("boss_id")) == "ch1_boss_mojia", "ch1_04 生成守桥人·墨蛟 Boss")
	if boss == null:
		await _finish(room)
		return

	# 关闭 Boss 伤害避免测试期间玩家死亡干扰状态
	boss.set("attack_damage", 0)
	# 1) 破韧进入硬直
	boss.call("take_poise_damage", float(boss.get("max_poise")) + 50.0)
	var st0: int = int(boss.get("_state"))
	var t0: float = float(boss.get("_state_timer"))
	_check(st0 == ST_STAGGER, "墨蛟韧性打空进入 STAGGER 硬直（state=%d）" % st0)
	_check(t0 > 1.9 and t0 <= 2.11, "初次破韧硬直时长约 2.1s（实际 %.2fs）" % t0)

	# 2) 硬直期间持续普攻/技能削韧：不得刷新/延长硬直计时，也不得重复触发
	var timer_after_1s: float = t0
	for i in range(30):
		boss.call("take_poise_damage", 50.0)
		boss.call("apply_poise_stagger", 2.8)
		await _physics(2)
		if int(boss.get("_state")) == ST_STAGGER:
			timer_after_1s = float(boss.get("_state_timer"))
	_check(int(boss.get("_state")) == ST_STAGGER, "硬直期间持续约 1s 连续削韧仍处于 STAGGER")
	_check(timer_after_1s < t0 - 0.25, "硬直计时未被后续削韧刷新（%.2fs → %.2fs）" % [t0, timer_after_1s])
	_check(absf(float(boss.get("current_poise"))) <= 0.01, "硬直期间不会把剩余韧性重置")

	# 3) 有限时间内自动起身：回满韧性 + 1.2s 起身免疫 + 反击起手（ROAR/IDLE）
	var exited: bool = false
	var frames_waited: int = 0
	for i in range(220):
		await _physics(1)
		frames_waited += 1
		if int(boss.get("_state")) != ST_STAGGER:
			exited = true
			break
	_check(exited, "持续受击下墨蛟仍必须在有限时间内自动脱离 STAGGER（等待 %.2fs）" % (float(frames_waited) / 60.0))
	var st_exit: int = int(boss.get("_state"))
	var immune: float = float(boss.get("_poise_immune_timer"))
	_check(st_exit != ST_STAGGER and st_exit != ST_DEAD, "起身后进入可用反击状态而非继续硬直/死亡（state=%d）" % st_exit)
	_check(absf(float(boss.get("current_poise")) - float(boss.get("max_poise"))) <= 0.01,
		"起身时回满韧性（%.0f/%.0f）" % [float(boss.get("current_poise")), float(boss.get("max_poise"))])
	_check(immune > 1.4 and immune <= 1.5, "起身获得 1.5s 削韧免疫（实际 %.2fs，V8 硬直保护契约）" % immune)
	_check(st_exit == 0 or st_exit == 1, "起身顺势进入 IDLE_COIL / ROAR_TELEGRAPH 反击起手（state=%d）" % st_exit)

	# 4) 起身免疫期内继续削韧：被拒绝，不破韧不扣韧性
	var poise_before: float = float(boss.get("current_poise"))
	boss.call("take_poise_damage", float(boss.get("max_poise")) + 200.0)
	boss.call("apply_poise_stagger", 2.8)
	_check(int(boss.get("_state")) != ST_STAGGER, "起身免疫期内不可再次被削韧硬直")
	_check(absf(float(boss.get("current_poise")) - poise_before) <= 0.01, "起身免疫期内韧性不被扣除")

	# 5) 免疫期结束（>1.5s）后可再次正常破韧
	await _physics(98)
	_check(float(boss.get("_poise_immune_timer")) <= 0.01, "约 1.5s 后起身削韧免疫结束")
	if int(boss.get("_state")) != ST_DEAD:
		boss.call("take_poise_damage", float(boss.get("max_poise")) + 20.0)
		_check(int(boss.get("_state")) == ST_STAGGER, "免疫结束后可再次正常破韧进入 STAGGER")

	# 6) Boss 血条文案五位数血量不裁切
	var lbl: Label = room.get("_boss_hp_label") as Label
	_check(lbl != null, "Boss 血条文案 Label 存在")
	if lbl != null:
		room.call("_on_boss_hp_updated", 17951, 40000, 2)
		var font: Font = lbl.get_theme_font("font")
		var text_w: float = font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x if font != null else 0.0
		_check(lbl.size.x >= 340.0 and lbl.position.x >= 0.0 and lbl.position.x + lbl.size.x <= 480.0,
			"Boss 血条文案框放宽并居中在视口内（x=%.0f w=%.0f）" % [lbl.position.x, lbl.size.x])
		_check(text_w <= lbl.size.x, "五位数血量二阶段文案完整容纳不截断（文字 %.0fpx ≤ 框 %.0fpx：%s）" % [text_w, lbl.size.x, lbl.text])

	await _finish(room)


func _finish(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	await _frames(2)
	Engine.time_scale = 1.0
	if _failures.is_empty():
		print("=== VERIFY_V7_2_MOJIA_STAGGER ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_V7_2_MOJIA_STAGGER FAILED (%d errors) ===" % _failures.size())
		quit(1)
