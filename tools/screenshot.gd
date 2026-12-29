extends SceneTree
## 开发自检脚本（2.5D）：自动启动游戏、模拟战斗并截图，保存到系统临时目录。
## 用法（项目根目录下）：
##   godot --path . -s res://tools/screenshot.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/main.tscn")
	for i in 12:
		await process_frame

	var main = current_scene
	var out_dir: String = OS.get_environment("TEMP")

	# 等敌人靠近
	for i in 70:
		await process_frame

	# 朝最近的敌人挥一刀，抓拍战斗画面
	var player = main.player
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
		dir = dir.normalized()
		player._facing = dir
		var yaw: float = atan2(-dir.z, dir.x)
		player.attack_requested.emit(player.global_position + dir * 0.25, yaw, player.damage, player.attack_range_scale)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join("ember_battle.png"))
	print("SHOT battle -> ", out_dir.path_join("ember_battle.png"))

	# 直接打开三选一强化面板并截图（面板要等 0.45 秒计时器结束才出现）
	main._open_reward()
	await create_timer(0.8).timeout
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join("ember_reward.png"))
	print("SHOT reward -> ", out_dir.path_join("ember_reward.png"))

	# 第 5 层 Boss 战画面
	main.hud.hide_reward()
	main.floor_num = 5
	main._build_floor()
	main.hud.set_floor(5)
	for i in 75:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join("ember_boss.png"))
	print("SHOT boss -> ", out_dir.path_join("ember_boss.png"))

	quit()