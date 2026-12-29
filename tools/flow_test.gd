extends SceneTree
## 无头流程自检（2.5D 版）：验证「3D 场景结构 → 移动/闪避 → 挥砍命中 → 清怪 → 三选一 → 进下一层 → Boss 层 → 死亡 → 重开」
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/flow_test.gd

var _passed := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, name: String) -> void:
	if cond:
		_passed += 1
		print("  PASS  ", name)
	else:
		_failed += 1
		print("  FAIL  ", name)


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5:
		await process_frame
	var main = current_scene

	print("0) 2.5D 场景结构")
	_check(main is Node3D, "主场景根节点是 Node3D")
	_check(main.get_node_or_null("Camera") is Camera3D, "场景里有 Camera3D 相机")
	_check(main.get_node_or_null("Sun") is DirectionalLight3D, "场景里有方向光源")
	_check(main.get_node_or_null("Floor") is MeshInstance3D, "场景里有 3D 地板")
	_check(main.player is CharacterBody3D, "玩家是 CharacterBody3D")
	_check(main.player.get_node_or_null("Sprite") is Sprite3D, "玩家外观是 Sprite3D 精灵")
	_check(main.player.get_node("Sprite").billboard == BaseMaterial3D.BILLBOARD_ENABLED, "玩家精灵开启了公告板（始终朝向相机）")

	print("1) 开局状态")
	_check(main.floor_num == 1 and main.kills == 0, "从第 1 层、0 击杀开始")
	_check(main.get_tree().get_nodes_in_group("enemies").size() == 4, "第 1 层生成 4 只敌人")
	_check(main.player.alive and main.player.hp == main.player.max_hp, "玩家满血存活")
	_check(absf(main.player.position.y) < 0.01, "玩家站在地面上（y = 0）")

	print("2) 玩家移动与闪避")
	var start_x: float = main.player.position.x
	Input.action_press("move_right")
	for i in 20:
		await physics_frame
	Input.action_release("move_right")
	_check(main.player.position.x > start_x + 0.5, "按住右移后位置沿 X 轴移动")
	_check(main.player.dash_ratio() <= 0.0, "开局闪避可用")
	Input.action_press("dash")
	var dashed := false
	for i in 5:
		await physics_frame
		if main.player.dash_ratio() > 0.0:
			dashed = true
	Input.action_release("dash")
	_check(dashed, "闪避触发并进入冷却")

	# 墙能挡住玩家（3D 碰撞生效）
	main.player.position = Vector3(-13.0, 0.0, 0.0)
	Input.action_press("move_left")
	for i in 60:
		await physics_frame
	Input.action_release("move_left")
	_check(main.player.position.x < -13.3 and main.player.position.x > -14.0, "左墙挡住玩家（x = %.2f）" % main.player.position.x)
	main.player.position = Vector3.ZERO
	await physics_frame
	await physics_frame

	print("3) 挥砍能对敌人造成伤害（3D 范围判定）")
	var target = null
	for e in main.get_tree().get_nodes_in_group("enemies"):
		target = e
		break
	# 把敌人挪到玩家右侧 1.4 米，确保挥砍的球形判定命中
	target.position = main.player.position + Vector3(1.4, 0.0, 0.0)
	await physics_frame
	await physics_frame
	var hp_before: float = target.hp
	main.player._facing = Vector3.RIGHT
	main.player.attack_requested.emit(main.player.position + Vector3(0.25, 0.0, 0.0), 0.0, main.player.damage, 1.0)
	for i in 6:
		await physics_frame
	_check(target.hp < hp_before, "挥砍命中，敌人掉血（%d -> %d）" % [int(hp_before), int(target.hp)])

	print("4) 清空房间后出现三选一")
	for e in main.get_tree().get_nodes_in_group("enemies"):
		e.take_damage(99999.0)
	await create_timer(0.7).timeout
	_check(main.state == 1, "全部击杀后进入 REWARD 状态")
	_check(main.hud._reward_layer.visible, "强化选择面板已显示")
	_check(main.hud._reward_box.get_child_count() == 3, "面板里有 3 个选项")

	print("5) 选择强化后进入下一层")
	var dmg_before: float = main.player.damage
	main._on_reward_chosen(0)
	_check(main.floor_num == 2, "层数 +1（当前第 %d 层）" % main.floor_num)
	_check(not main.hud._reward_layer.visible, "选择后强化面板隐藏")
	_check(main.get_tree().get_nodes_in_group("enemies").size() > 0, "新一层重新生成敌人")
	_check(main.player.damage >= dmg_before, "强化已作用到玩家属性")

	print("6) 第 5 层为 Boss 层")
	main.floor_num = 5
	main._build_floor()
	var has_boss := false
	for e in main.get_tree().get_nodes_in_group("enemies"):
		if e.is_boss:
			has_boss = true
	_check(has_boss, "第 5 层刷出 Boss")
	_check(main.get_node("Obstacles").get_child_count() >= 2, "每层都有随机岩石")

	print("6b) 法师与 Boss 会发射弹幕")
	var EnemyScript = load("res://scripts/enemy.gd")
	var EnemyScene = load("res://scenes/enemy.tscn")
	var ProjScript = load("res://scripts/projectile.gd")
	main.floor_num = 6
	main._build_floor()
	for c in main.get_tree().get_nodes_in_group("enemies"):
		c.queue_free()
	await process_frame
	for k in [EnemyScript.Kind.MAGE, EnemyScript.Kind.BOSS]:
		var e = EnemyScene.instantiate()
		e.setup(k, 1)
		e.projectile_parent = main.get_node("FX")
		e.position = main.player.position + Vector3(6.5, 0.0, 0.0)
		e.add_to_group("enemies")
		main.get_node("Actors/Enemies").add_child(e)
	main._enemies_alive = 2
	main.player._invuln = 999.0     # 测试期间让玩家免疫，专注观察弹幕
	var saw_proj := false
	for i in 240:
		await physics_frame
		for c in main.get_node("FX").get_children():
			if c.get_script() == ProjScript:
				saw_proj = true
	main.player._invuln = 0.0
	_check(saw_proj, "法师/Boss 在 4 秒内发射出了弹幕")

	print("7) 玩家死亡进入结算，再重新开始")
	main.player.take_damage(99999.0)
	await process_frame
	_check(main.state == 2, "玩家死亡后进入 GAME_OVER")
	_check(main.hud._over_layer.visible, "结算面板已显示")
	main.start_run()
	await process_frame
	_check(main.floor_num == 1 and main.kills == 0, "重新开始后回到第 1 层")
	_check(main.player.alive and main.player.max_hp == 100.0, "重新开始后玩家属性重置")

	print("")
	print("测试结果：%d 项通过，%d 项失败" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)