extends SceneTree
## 开发自检脚本（B 版 · 2.5D）：自动启动游戏、走一遍「武器选择 → 战斗 → 大招 → 三选一 → Boss」并截图，保存到系统临时目录。
## 用法（项目根目录下）：
##   godot --path . -s res://tools/screenshot.gd

func _initialize() -> void:
	_run.call_deferred()


func _shot(main, out_dir: String, file_name: String, label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file_name))
	print("SHOT %s -> %s" % [label, out_dir.path_join(file_name)])


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/main.tscn")
	for i in 14:
		await process_frame

	var main = current_scene
	var out_dir: String = OS.get_environment("TEMP")

	# ① 开局五选一武器面板
	await _shot(main, out_dir, "ember_weapon_select.png", "weapon_select")

	# ② 选择祖传宝剑，进入第 1 层
	main._on_weapon_chosen("sword")
	for i in 40:
		await process_frame
	var player = main.player

	# 把最近的敌人拉到面前，朝它挥一刀并截下「挥砍 + 伤害飘字」的画面
	var nearest = null
	var best := 1e9
	for e in get_nodes_in_group("enemies"):
		var d: float = e.global_position.distance_to(player.global_position)
		if d < best:
			best = d
			nearest = e
	if nearest != null:
		var dir: Vector3 = nearest.global_position - player.global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.05 else Vector3.RIGHT
		nearest.global_position = player.global_position + dir * 1.35
		nearest.speed = 0.0
		nearest._knock = Vector3.ZERO
		player.debug_aim = dir
		await physics_frame
		player._attack_cd = 0.0
		player._do_normal()
		for i in 3:
			await physics_frame
		player.debug_aim = null
	await _shot(main, out_dir, "ember_battle.png", "battle")

	# ③ 大招「剑阵」：能量充满后原地释放
	for i in 30:
		await physics_frame
	player.energy = player.MAX_ENERGY
	player.debug_aim = Vector3.RIGHT
	player._do_ultimate()
	for i in 5:
		await physics_frame
	player.debug_aim = null
	await _shot(main, out_dir, "ember_ult.png", "ult")

	# ④ 三选一强化面板（要等 0.45 秒计时器结束才出现）
	main._open_reward()
	await create_timer(0.8).timeout
	for i in 4:
		await process_frame
	await _shot(main, out_dir, "ember_reward.png", "reward")

	# ⑤ 第 5 层 Boss 战画面
	main.hud.hide_reward()
	main.state = main.State.PLAYING
	main.floor_num = 5
	main._build_floor()
	main.hud.set_floor(5)
	for i in 85:
		await process_frame
	await _shot(main, out_dir, "ember_boss.png", "boss")

	quit()