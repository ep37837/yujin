extends SceneTree
## 开发自检脚本（D 版 · 2.5D 关卡 + 海克斯）：自动启动游戏并走一遍「武器选择 → 战斗房（清怪/大招/开门）→ 宝箱房 →
## 商店房 → 大BOSS 房 → 海克斯三选一（刷新一格）→ 通关结算」并截图，保存到系统临时目录。
## 用法（项目根目录下）：
##   godot --path . -s res://tools/screenshot.gd

func _initialize() -> void:
	_run.call_deferred()


func _shot(out_dir: String, file_name: String, label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file_name))
	print("SHOT %s -> %s" % [label, out_dir.path_join(file_name)])


func _find_cell(dungeon, type_name: String) -> Vector2i:
	for c in dungeon.rooms.keys():
		if dungeon.rooms[c]["type"] == type_name:
			return c
	return Vector2i(999, 999)


func _run() -> void:
	# E 部分：截图使用独立临时存档，绝不读写玩家真实存档
	var SaveData = load("res://scripts/save_data.gd")
	SaveData.path = "user://shot_save.json"
	SaveData.delete_save()
	await process_frame
	change_scene_to_file("res://scenes/main.tscn")
	for i in 14:
		await process_frame

	var main = current_scene
	var out_dir: String = OS.get_environment("TEMP")

	# ① 开局五选一武器面板
	await _shot(out_dir, "ember_weapon_select.png", "weapon_select")

	# ② 选择祖传宝剑 → 第 1 小层起点房（门 + 小地图）
	main._on_weapon_chosen("sword")
	for i in 30:
		await process_frame
	await _shot(out_dir, "ember_room_start.png", "room_start")

	# ③ 战斗房：朝冲过来的敌人挥一刀（伤害飘字）+ 大招「剑阵」
	var player = main.player
	player._invuln = 999.0
	var bcell: Vector2i = _find_cell(main.dungeon, "battle")
	main._enter_room(bcell, "N")
	for i in 50:
		await physics_frame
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
		nearest._attack_cd = 9999.0
		nearest._knock = Vector3.ZERO
		player.debug_aim = dir
		await physics_frame
		player._attack_cd = 0.0
		player._do_normal()
		for i in 3:
			await physics_frame
		player.debug_aim = null
	await _shot(out_dir, "ember_battle.png", "battle")

	# 大招
	for i in 20:
		await physics_frame
	player.energy = player.MAX_ENERGY
	player.debug_aim = Vector3.RIGHT
	player._do_ultimate()
	for i in 5:
		await physics_frame
	player.debug_aim = null
	await _shot(out_dir, "ember_ult.png", "ult")

	# ④ 清空战斗房：门变「可通行」，金币飘字
	for e in get_nodes_in_group("enemies"):
		e.take_damage(999999.0)
	for i in 10:
		await physics_frame
	await _shot(out_dir, "ember_room_clear.png", "room_clear")

	# ⑤ 宝箱房
	var tcell: Vector2i = _find_cell(main.dungeon, "treasure")
	main._enter_room(tcell, "N")
	for i in 12:
		await physics_frame
	await _shot(out_dir, "ember_treasure.png", "treasure")

	# ⑥ 商店房
	var scell: Vector2i = _find_cell(main.dungeon, "shop")
	main._enter_room(scell, "N")
	for i in 12:
		await physics_frame
	await _shot(out_dir, "ember_shop.png", "shop")

	# ⑦ 第 3 小层：大BOSS 房
	main.floor_num = 3
	main._build_floor()
	for i in 5:
		await physics_frame
	main._enter_room(main.dungeon.boss_cell, "N")
	for i in 45:
		await physics_frame
	await _shot(out_dir, "ember_boss.png", "boss")

	# ⑧ 击败大BOSS → 海克斯三选一面板（先刷新第 2 张，展示「已刷新」状态）
	for e in get_nodes_in_group("enemies"):
		e.take_damage(99999999.0)
	await create_timer(0.8).timeout
	for i in 4:
		await process_frame
	main._on_reward_refresh(1)
	for i in 10:
		await process_frame
	await _shot(out_dir, "ember_reward.png", "reward")
	main._on_reward_chosen(0)
	for i in 4:
		await process_frame

	# ⑨ 第 15 层最终大BOSS → 通关结算面板
	main.floor_num = 15   # 15 层 = 第 5 大层（魔王城）第 3 小层
	main._build_floor()
	for i in 5:
		await physics_frame
	main._enter_room(main.dungeon.boss_cell, "N")
	for i in 10:
		await physics_frame
	for e in get_nodes_in_group("enemies"):
		e.take_damage(999999999.0)
	await create_timer(0.8).timeout
	main._on_reward_chosen(0)
	for i in 6:
		await process_frame
	await _shot(out_dir, "ember_victory.png", "victory")

	# ⑩ 海克斯三档卡片展示（蓝 / 紫 / 金 各一张，仅用于看样式）
	var Hexes = load("res://scripts/hexes.gd")
	main.hud.hide_game_over()
	main.hud.show_reward([Hexes.find("b_swift"), Hexes.find("p_guard"), Hexes.find("g_ember")], [false, true, false])
	for i in 6:
		await process_frame
	await _shot(out_dir, "ember_hex_tiers.png", "hex_tiers")
	main.hud.hide_reward()

	# ⑪ E 部分：暂停菜单 → 主菜单 → 局外营地（第 1 层 / NPC 对话 / 传送石碑 / 第 2 层）
	main._show_weapon_select()
	main._on_weapon_chosen("sword")
	for i in 20:
		await process_frame
	main.coins = 126
	main._toggle_pause()
	for i in 6:
		await process_frame
	await _shot(out_dir, "ember_pause.png", "pause")
	main._resume_from_pause()
	main._bank_run_coins(false)
	for i in 3:
		await process_frame

	change_scene_to_file("res://scenes/title.tscn")
	for i in 10:
		await process_frame
	await _shot(out_dir, "ember_title.png", "title")

	change_scene_to_file("res://scenes/hub.tscn")
	for i in 16:
		await process_frame
	var hub = current_scene
	hub._set_layer(1)
	for i in 16:
		await process_frame
	await _shot(out_dir, "ember_hub.png", "hub")

	# 铁匠对话（金币足够：营地里已有刚才存入的金币 + 通关奖励）
	SaveData.add_gold(60)
	hub._update_header()
	for it in hub._interactables:
		if String(it["kind"]) == "npc" and String(it["data"]["id"]) == "blacksmith":
			hub._avatar.position = Vector3(it["pos"].x + 1.2, 0.0, it["pos"].z + 0.6)
			break
	hub._update_focus()
	hub._try_interact()
	for i in 8:
		await process_frame
	await _shot(out_dir, "ember_hub_dialog.png", "hub_dialog")
	hub._close_dialog()

	# 传送石碑（五层全通后列出 1~5 层）
	for it in hub._interactables:
		if String(it["kind"]) == "stone":
			hub._avatar.position = Vector3(it["pos"].x, 0.0, it["pos"].z + 0.8)
			break
	hub._update_focus()
	hub._try_interact()
	for i in 8:
		await process_frame
	await _shot(out_dir, "ember_hub_teleport.png", "hub_teleport")
	hub._on_dialog_option("tp:2")
	for i in 14:
		await process_frame
	await _shot(out_dir, "ember_hub_layer2.png", "hub_layer2")

	SaveData.delete_save()
	quit()