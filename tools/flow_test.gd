extends SceneTree
## 无头流程自检（D 版：关卡结构 + 海克斯）：
## 海克斯三档池(蓝/紫/金)与抽取权重、三选一、每格刷新 1 次(不降档) → 世界配置表(5大层×3小层) →
## 房间地图生成(5~8房，连通，含起点/BOSS/商店/宝箱) → 开局进入第 1 小层起点房 →
## 小地图(已去过/相邻未去) → 战斗房(封锁门→清怪→开门) → 宝箱房拾取金币 →
## 商店房金币不足/购买生效 → BOSS 房小BOSS → 海克斯三选一/刷新/生效 → 下一小层 → 第 3 小层大BOSS →
## 下一大层(精灵之森) → 主题敌人池 → 死亡结算 → 重新选武器 → 第 15 层大BOSS → 通关结算 →
## 海克斯效果逐项生效 + 不死鸟之羽复活
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/flow_test.gd

const WorldDataPath := "res://scripts/world_data.gd"
const DungeonPath := "res://scripts/dungeon.gd"
const HexesPath := "res://scripts/hexes.gd"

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


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## F 部分：金币要乘上玩家的 coin_mult（海克斯「财富猎手」+50%），断言时按同样规则换算
func _with_mult(p, base: int) -> int:
	var m: float = 1.0
	if p != null:
		m = float(p.coin_mult)
	if m == 1.0:
		return base
	return int(round(float(base) * m))


func _fx_labels(main) -> int:
	var n := 0
	for c in main.fx.get_children():
		if c is Label3D:
			n += 1
	return n


## 走进门之后会先进入主题回廊自动前进（约 2 秒 / 120+ 物理帧），等到真正进了下一间房再断言
func _ride_corridor(main, max_frames: int = 400) -> int:
	var n := 0
	while main._corridor_active and n < max_frames:
		await physics_frame
		n += 1
	return n


func _find_cell(dungeon, type_name: String) -> Vector2i:
	for c in dungeon.rooms.keys():
		if dungeon.rooms[c]["type"] == type_name:
			return c
	return Vector2i(999, 999)


func _battle_cell(dungeon) -> Vector2i:
	return _find_cell(dungeon, "battle")


## 玩家身上所有会被海克斯改动的字段（用于验证「选中后确实生效」）
func _hex_stats(p) -> Array:
	return [
		p.damage, p.attack_speed, p.max_hp, p.dash_cooldown_max, p.max_mp, p.mp_regen,
		p.lifesteal, p.attack_range_scale, p.special_mult, p.special_cost_mult, p.counter_mult,
		p.counter_time_max, p.energy_gain_mult, p.hp_regen, p.kill_heal, p.coin_mult,
		p.berserk, p.ult_mult, p.attack_mult, float(p.revive_charges), p.guard_energy,
	]


func _hex_stats_changed(a: Array, b: Array) -> bool:
	for i in mini(a.size(), b.size()):
		if absf(float(a[i]) - float(b[i])) > 0.0001:
			return true
	return false


func _run() -> void:
	# E 部分：自检使用独立临时存档，绝不读写玩家真实存档 user://save.json
	var SaveData = load("res://scripts/save_data.gd")
	SaveData.path = "user://flow_test_save.json"
	SaveData.delete_save()
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5:
		await process_frame
	var main = current_scene
	var Weapons = load("res://scripts/weapons.gd")
	var WorldData = load(WorldDataPath)
	var Dungeon = load(DungeonPath)
	var PState = main.State

	# ============================================================ 0) 场景 + 武器选择（回归）
	print("0) 场景结构 + 开局武器选择（回归）")
	_check(main is Node3D, "主场景根节点是 Node3D")
	_check(main.get_node_or_null("Camera") is Camera3D, "场景里有 Camera3D 相机")
	_check(main.get_node_or_null("Room") is Node3D, "场景里有专门放房间物件（门/宝箱/商店）的 Room 节点")
	_check(main.state == PState.WEAPON_SELECT, "进入游戏先处于 WEAPON_SELECT 状态")
	_check(main.hud._weapon_layer.visible and main.hud._weapon_box.get_child_count() == 5, "武器选择面板显示 5 把武器")
	var locked_count := 0
	for b in main.hud._weapon_box.get_children():
		if b.disabled:
			locked_count += 1
	_check(locked_count == 4, "未解锁的 4 把武器灰色锁定")

	# ============================================================ D) 海克斯池：蓝 / 紫 / 金三档、抽取权重、刷新规则
	print("D) 海克斯：蓝/紫/金三档池、三选一、每格刷新一次")
	var Hexes = load(HexesPath)
	var tier_counts := {0: 0, 1: 0, 2: 0}
	var ids_seen := {}
	var hex_data_ok := true
	for h in Hexes.POOL:
		if not [0, 1, 2].has(int(h.get("tier", -1))) or String(h.get("name", "")) == "" or String(h.get("desc", "")) == "" or String(h.get("id", "")) == "":
			hex_data_ok = false
		if ids_seen.has(String(h.get("id", ""))):
			hex_data_ok = false
		ids_seen[String(h.get("id", ""))] = true
		tier_counts[int(h.get("tier", 0))] += 1
	_check(hex_data_ok, "海克斯池数据完整（id 唯一、都有名称和描述、档位都在 0/1/2）")
	_check(tier_counts[0] >= 5 and tier_counts[1] >= 5 and tier_counts[2] >= 5, "蓝/紫/金三档各至少 5 个海克斯（%d / %d / %d 个）" % [tier_counts[0], tier_counts[1], tier_counts[2]])
	var c_blue: Color = Hexes.tier_color(0)
	var c_purple: Color = Hexes.tier_color(1)
	var c_gold: Color = Hexes.tier_color(2)
	_check(c_blue.b > c_blue.r and c_blue.b > c_blue.g and c_purple.r > 0.55 and c_purple.b > 0.8 and c_purple.g < c_purple.b and c_gold.r > 0.9 and c_gold.g > 0.6 and c_gold.b < 0.5, "三档颜色分别为蓝 / 紫 / 金")
	_check(Hexes.tier_name(0) != Hexes.tier_name(1) and Hexes.tier_name(1) != Hexes.tier_name(2), "三档名称不同（%s / %s / %s）" % [Hexes.tier_name(0), Hexes.tier_name(1), Hexes.tier_name(2)])
	var w1: Array = Hexes.weights_for(1)
	var w8: Array = Hexes.weights_for(8)
	var w15: Array = Hexes.weights_for(15)
	_check(absf(w1[0] + w1[1] + w1[2] - 100.0) < 0.01 and absf(w15[0] + w15[1] + w15[2] - 100.0) < 0.01, "每层三档权重之和为 100")
	_check(w1[2] < w8[2] and w8[2] < w15[2], "金色（传说）概率随层数提高（第1层 %.1f%% → 第8层 %.1f%% → 第15层 %.1f%%）" % [w1[2], w8[2], w15[2]])
	_check(w1[1] < w8[1] and w8[1] < w15[1], "紫色（史诗）概率随层数提高（第1层 %.1f%% → 第8层 %.1f%% → 第15层 %.1f%%）" % [w1[1], w8[1], w15[1]])
	_check(w1[0] > w8[0] and w8[0] > w15[0], "蓝色（稀有）概率随层数降低（第1层 %.1f%% → 第15层 %.1f%%）" % [w1[0], w15[0]])
	var hrng := RandomNumberGenerator.new()
	hrng.seed = 20261230
	var roll_ok := true
	var distinct_ok := true
	var tier_hist := {0: 0, 1: 0, 2: 0}
	for n in 300:
		var three: Array = Hexes.roll(1, 3, hrng)
		if three.size() != 3:
			roll_ok = false
		var seen_in_group := {}
		for h in three:
			if seen_in_group.has(String(h["id"])) or not ids_seen.has(String(h["id"])):
				distinct_ok = false
			seen_in_group[String(h["id"])] = true
			if not h.has("name") or not h.has("desc") or not h.has("tier"):
				roll_ok = false
			tier_hist[int(h["tier"])] += 1
	_check(roll_ok, "三选一每次返回 3 个带名称/描述/档位的合法海克斯")
	_check(distinct_ok, "同一次三选一里的 3 个海克斯互不重复（300 组抽样）")
	_check(tier_hist[0] > tier_hist[1] and tier_hist[1] > tier_hist[2] and tier_hist[2] > 0, "第 1 层抽样 900 张：蓝 > 紫 > 金（%d / %d / %d 张）" % [tier_hist[0], tier_hist[1], tier_hist[2]])
	var ref_ok := true
	var ref_no_downgrade := true
	var ref_diff_ok := true
	var ref_upgrade_count := 0
	for n in 400:
		var three6: Array = Hexes.roll(6, 3, hrng)
		var pick_idx: int = hrng.randi_range(0, 2)
		var others: Array[String] = []
		for i in 3:
			if i != pick_idx:
				others.append(String(three6[i]["id"]))
		var old_tier: int = int(three6[pick_idx]["tier"])
		var nh: Dictionary = Hexes.refresh(6, three6[pick_idx], others, hrng)
		if nh.is_empty() or not ids_seen.has(String(nh.get("id", ""))):
			ref_ok = false
		var new_tier: int = int(nh.get("tier", 0))
		if new_tier < old_tier:
			ref_no_downgrade = false
		if new_tier > old_tier:
			ref_upgrade_count += 1
		if String(nh.get("id", "")) == String(three6[pick_idx]["id"]) or others.has(String(nh.get("id", ""))):
			ref_diff_ok = false
	_check(ref_ok, "刷新返回合法的海克斯（400 次抽样）")
	_check(ref_no_downgrade, "刷新不会降档（400 次抽样，其中 %d 次升档）" % ref_upgrade_count)
	_check(ref_diff_ok, "刷新后的海克斯与原来以及同组另外两个都不同")

	# ============================================================ 1) 世界配置表
	print("1) 世界配置表：5 大层 × 3 小层")
	var names: Array = []
	for t in WorldData.THEMES:
		names.append(t["name"])
	_check(names == ["王国", "精灵之森", "矮人国", "女巫谷", "魔王城"], "5 个大层名称与顺序：王国→精灵之森→矮人国→女巫谷→魔王城")
	_check(WorldData.SUBFLOORS_PER_LAYER == 3, "每个大层 3 个小层")
	_check(WorldData.total_floors() == 15, "总层数 = 5×3 = 15")
	_check(WorldData.ROOMS_MIN == 5 and WorldData.ROOMS_MAX == 8, "每个小层 5~8 间房")
	_check(WorldData.theme_of(1)["name"] == "王国" and WorldData.theme_of(3)["name"] == "王国", "第 1~3 层 → 王国")
	_check(WorldData.theme_of(4)["name"] == "精灵之森" and WorldData.theme_of(7)["name"] == "矮人国", "第 4~6 层 → 精灵之森，7~9 层 → 矮人国")
	_check(WorldData.theme_of(10)["name"] == "女巫谷" and WorldData.theme_of(15)["name"] == "魔王城", "第 10~12 层 → 女巫谷，第 13~15 层 → 魔王城")
	_check(WorldData.layer_index(1) == 1 and WorldData.subfloor_of(1) == 1, "第 1 层 = 第 1 大层第 1 小层")
	_check(WorldData.layer_index(4) == 2 and WorldData.subfloor_of(4) == 1, "第 4 层 = 第 2 大层第 1 小层")
	_check(WorldData.layer_index(15) == 5 and WorldData.subfloor_of(15) == 3, "第 15 层 = 第 5 大层第 3 小层")
	_check(WorldData.is_big_boss_floor(3) and not WorldData.is_big_boss_floor(2) and WorldData.is_big_boss_floor(15), "每大层第 3 小层是大BOSS层")
	var themes_ok := true
	for t in WorldData.THEMES:
		if t["pool"].is_empty() or String(t["miniboss"]["name"]) == "" or String(t["boss"]["name"]) == "":
			themes_ok = false
	_check(themes_ok, "每个大层都有敌人池 / 小BOSS / 大BOSS")
	_check(String(WorldData.theme_of(4)["weapon"]) == "bow" and String(WorldData.theme_of(7)["weapon"]) == "hammer" and String(WorldData.theme_of(10)["weapon"]) == "staff", "各大层对应武器：长弓(精灵之森)/重锤(矮人国)/法杖(女巫谷)")

	# ============================================================ 2) 房间地图生成
	print("2) 房间地图生成（随机游走 5~8 间房）")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261229
	var gen_ok := true
	var map_sizes := {}
	var connectivity_ok := true
	var symmetric_ok := true
	var types_ok := true
	var gen_count := 150
	for n in gen_count:
		var d = Dungeon.new()
		var rc: int = rng.randi_range(WorldData.ROOMS_MIN, WorldData.ROOMS_MAX)
		d.generate(rc, rng)
		map_sizes[d.rooms.size()] = true
		if d.rooms.size() != rc or d.rooms.size() < 5 or d.rooms.size() > 8:
			gen_ok = false
		var counts := {"start": 0, "boss": 0, "shop": 0, "treasure": 0, "battle": 0}
		for c in d.rooms.keys():
			counts[d.rooms[c]["type"]] += 1
			if not d.is_reachable(c):
				connectivity_ok = false
			for dir in d.neighbors(c):
				var nb: Vector2i = c + d.DIRS[dir]
				if not d.rooms.has(nb) or not d.neighbors(nb).has(d.OPPOSITE[dir]):
					symmetric_ok = false
		if counts["start"] != 1 or counts["boss"] != 1 or counts["shop"] != 1 or counts["treasure"] != 1:
			types_ok = false
		if d.rooms[d.start_cell]["type"] != "start" or not d.rooms[d.start_cell]["cleared"]:
			types_ok = false
		if d.rooms[d.boss_cell]["type"] != "boss" or d.boss_cell == d.start_cell:
			types_ok = false
	_check(gen_ok, "生成的房间数都在 5~8 之间")
	_check(connectivity_ok, "所有房间都与起点连通")
	_check(symmetric_ok, "相邻关系可来回通行（A 有 B 方向的门 ⇔ B 有反方向的门）")
	_check(types_ok, "每张地图都有且仅有 1 间起点 / BOSS / 商店 / 宝箱房（起点房开局已清空）")
	_check(map_sizes.size() >= 3, "房间数量会随机变化（本次采样出现 %d 种数量）" % map_sizes.size())
	_check(Dungeon.DIRS.values().size() == 4 and Dungeon.OPPOSITE["N"] == "S" and Dungeon.OPPOSITE["E"] == "W", "方向定义 N/S/W/E 正确")

	# ============================================================ 3) 开始一局 → 第 1 小层
	print("3) 开局：进入第 1 大层第 1 小层的起点房")
	main._on_weapon_chosen("sword")
	await process_frame
	await physics_frame
	_check(main.state == PState.PLAYING, "选择祖传宝剑后进入 PLAYING")
	_check(main.floor_num == 1 and main.coins == 0 and main.kills == 0, "从第 1 层、0 金币、0 击杀开始")
	_check(main.dungeon != null and main.dungeon.rooms.size() >= 5 and main.dungeon.rooms.size() <= 8, "生成了 5~8 间房的第 1 小层地图")
	_check(main.current_cell == main.dungeon.start_cell, "玩家位于起点房")
	_check(main.dungeon.rooms[main.current_cell]["visited"] == true, "起点房标记为已去过")
	_check(main.hud._floor_label.text.find("王国") >= 0 and main.hud._floor_label.text.find("小层 1/3") >= 0, "顶部标题显示「王国 · 小层 1/3」（%s）" % main.hud._floor_label.text)
	_check(main.hud._minimap.dungeon == main.dungeon and main.hud._minimap.current_cell == main.current_cell, "小地图已绑定当前小层与所在房间")
	_check(main.hud._coins_label.text == "金币：0", "HUD 显示金币：0")
	_check(main.get_tree().get_nodes_in_group("enemies").size() == 0, "起点房没有敌人")
	var start_neighbors: Array = main.dungeon.neighbors(main.current_cell)
	_check(start_neighbors.size() >= 1, "起点房至少有 1 扇门（%d 扇）" % start_neighbors.size())
	_check(main._doors.size() == start_neighbors.size(), "摆出的门数量与相邻房间数量一致")
	var start_door_ok := true
	for dir in main._doors.keys():
		if main._doors[dir]["label"].text != "可通行":
			start_door_ok = false
	_check(start_door_ok, "起点房的门是打开的（金色「可通行」）")

	# ============================================================ 4) 走进门 → 切换房间
	print("4) 清空的房间：走到门边就切到相邻房间")
	var p = main.player
	p._invuln = 999.0
	var first_dir: String = start_neighbors[0]
	var first_target: Vector2i = main.current_cell + main.dungeon.DIRS[first_dir]
	var door_pos: Vector3 = main.DOOR_POS[first_dir]
	p.position = door_pos
	await _wait(4)
	_check(main._corridor_active, "走到 %s 门边先进入主题回廊（不是直接传送）" % first_dir)
	_check(main._props.feature == "corridor" and main._props.prop_count >= 10, "回廊里摆出了 3D 布景（%s，%d 件）" % [main._props.feature, main._props.prop_count])
	_check(not main._room_root.visible, "回廊期间原房间的门/宝箱/商品被隐藏")
	_check(p.auto_walk and p.position.z > main.CORRIDOR_END_Z, "主角在回廊里自动向前走（z=%.2f）" % p.position.z)
	_check(main.hud._prompt_label.text.find("回廊") >= 0 if main.hud.get("_prompt_label") != null else true, "HUD 提示正在穿过回廊")
	_check(main.current_cell == main.dungeon.start_cell, "回廊走完之前仍算在原房间（不会提前切房）")
	var corr_frames: int = await _ride_corridor(main)
	_check(not main._corridor_active and corr_frames >= 40 and corr_frames <= 400, "沿回廊走到尽头后结束过渡（%d 物理帧）" % corr_frames)
	_check(not p.auto_walk, "进入新房间后恢复玩家手动操作")
	_check(main._props.feature != "corridor" and main._props.visible, "进入新房间后回廊布景换回房间布景（%s）" % main._props.feature)
	_check(main._room_root.visible, "进入新房间后门/房间物件重新显示")
	_check(main.current_cell == first_target, "从 %s 门出去，经回廊进入了相邻房间 %s" % [first_dir, str(first_target)])
	_check(main.dungeon.rooms[first_target]["visited"] == true, "新房间被标记为已去过")
	var enter_pos: Vector3 = main.DOOR_ENTER_POS[first_dir]
	_check(Vector2(p.position.x - enter_pos.x, p.position.z - enter_pos.z).length() < 0.6, "玩家出现在新房间对应那扇门的内侧（%s）" % str(enter_pos))
	_check(main.hud._minimap.current_cell == main.current_cell, "小地图当前房间同步更新")
	_check(main.hud._minimap._is_visible(main.dungeon.start_cell), "小地图上能看到已去过的起点房")

	# ============================================================ 5) 战斗房：封锁门 → 清怪 → 开门
	print("5) 战斗房：门封锁 → 清空敌人 → 门开启并掉落金币")
	var bcell: Vector2i = _battle_cell(main.dungeon)
	_check(main.dungeon.rooms.has(bcell), "小层地图里存在战斗房")
	main._enter_room(bcell, "")
	await _wait(3)
	var room: Dictionary = main.dungeon.room_at(bcell)
	_check(room["type"] == "battle" and room["cleared"] == false, "进入战斗房，房间未清空")
	var enemies_now: Array = get_nodes_in_group("enemies")
	_check(enemies_now.size() >= 2 and main._enemies_alive == enemies_now.size(), "战斗房生成了至少 2 只敌人（%d 只）" % enemies_now.size())
	var locked_ok: bool = main._doors.size() > 0
	for dir in main._doors.keys():
		if main._doors[dir]["label"].text != "已封锁":
			locked_ok = false
	_check(locked_ok, "未清空时所有门显示「已封锁」")
	# 未清空时走到门边不能切房
	var some_dir: String = main._doors.keys()[0]
	p.position = main.DOOR_POS[some_dir]
	await _wait(4)
	_check(main.current_cell == bcell, "未清空房间时走到门边不会切换房间")
	p.position = Vector3.ZERO
	await _wait(2)

	# 回归：普攻能打中房间里的敌人并攒能量
	var target = enemies_now[0]
	for e in enemies_now:
		e.speed = 0.0
		e._attack_cd = 9999.0
	target.position = Vector3(1.3, 0.0, 0.0)
	target._knock = Vector3.ZERO
	p.position = Vector3.ZERO
	p.debug_aim = Vector3.RIGHT
	p.energy = 0.0
	p._attack_cd = 0.0
	var hp_t: float = target.hp
	Input.action_press("attack")
	await _wait(2)
	Input.action_release("attack")
	await _wait(4)
	_check(target.hp < hp_t and p.energy > 0.0, "普攻命中房间里的敌人并积攒能量（回归）")
	_check(_fx_labels(main) > 0, "命中出现伤害飘字（回归）")

	# 击杀全部敌人
	var coins_before: int = main.coins
	var kills_before: int = main.kills
	for e in get_nodes_in_group("enemies"):
		e.take_damage(999999.0)
	await _wait(3)
	_check(room["cleared"] == true, "全部击杀后房间标记为已清空")
	_check(main.coins > coins_before, "击杀掉落金币（%d → %d）" % [coins_before, main.coins])
	_check(main.kills == kills_before + enemies_now.size(), "击杀数正确累加")
	var open_ok: bool = main._doors.size() > 0
	for dir in main._doors.keys():
		if main._doors[dir]["label"].text != "可通行":
			open_ok = false
	_check(open_ok, "清空后房门变为「可通行」")
	# 现在走到门边可以切房
	var bdir: String = main._doors.keys()[0]
	var bnext: Vector2i = main.current_cell + main.dungeon.DIRS[bdir]
	p.position = main.DOOR_POS[bdir]
	await _wait(4)
	_check(main._corridor_active, "清空后走到门边先进入回廊")
	await _ride_corridor(main)
	_check(main.current_cell == bnext, "清空后走到门边经回廊成功切到相邻房间")

	# ============================================================ 6) 小地图显示已去过房间
	print("6) 小地图：显示已去过的房间与相邻未探索房间")
	var visited := 0
	for c in main.dungeon.rooms.keys():
		if main.dungeon.rooms[c]["visited"]:
			visited += 1
	_check(visited >= 2 and main.dungeon.rooms[main.current_cell]["visited"], "已去过的房间数在增加（当前 %d 间，所在房间已访问）" % visited)
	var minimap_ok := true
	for c in main.dungeon.rooms.keys():
		if main.dungeon.rooms[c]["visited"] and not main.hud._minimap._is_visible(c):
			minimap_ok = false
	_check(minimap_ok, "所有已去过的房间都会画在小地图上")
	var adj_ok := false
	for c in main.dungeon.rooms.keys():
		if not main.dungeon.rooms[c]["visited"]:
			for dir in main.dungeon.neighbors(c):
				var nb: Dictionary = main.dungeon.rooms.get(c + main.dungeon.DIRS[dir], {})
				if not nb.is_empty() and nb["visited"]:
					adj_ok = main.hud._minimap._is_visible(c)
	_check(adj_ok, "与已去过房间相邻的未探索房间显示为灰色轮廓")

	# ============================================================ 7) 宝箱房
	print("7) 宝箱房：走近余烬结晶拾取金币")
	var tcell: Vector2i = _find_cell(main.dungeon, "treasure")
	main._enter_room(tcell, "N")   # 从门进来站在门内侧，不会一进门就踩到中央的结晶
	await _wait(3)
	_check(get_nodes_in_group("pickup").size() == 1, "宝箱立牌前生成了 1 个余烬结晶")
	var c0: int = main.coins
	p.position = Vector3(0.0, 0.0, -1.8)
	await _wait(4)
	_check(main.coins == c0 + _with_mult(p, 15), "靠近拾取后金币 +15（%d → %d）" % [c0, main.coins])
	_check(get_nodes_in_group("pickup").size() == 0, "拾取后结晶消失")
	_check(main.hud._coins_label.text == "金币：%d" % main.coins, "HUD 金币数同步更新")

	# ============================================================ 8) 商店房
	print("8) 商店房：金币不足买不了，金币够就自动购买")
	var scell: Vector2i = _find_cell(main.dungeon, "shop")
	main._enter_room(scell, "")
	await _wait(3)
	var items: Array = get_nodes_in_group("shop_item")
	_check(items.size() == 3, "商店房摆出 3 件商品（当前 %d 件）" % items.size())
	# 金币不足
	main.coins = 0
	main.hud.set_coins(0)
	var heal_item = null
	var dmg_item = null
	for it in items:
		var oid: String = it.get_meta("offer")["id"]
		if oid == "heal":
			heal_item = it
		elif oid == "damage":
			dmg_item = it
	p.position = Vector3(heal_item.position.x, 0.0, heal_item.position.z + 0.5)
	await _wait(4)
	_check(bool(heal_item.get_meta("sold")) == false, "金币不足时买不了商品")
	_check(main.hud._prompt_label.text.find("金币不足") >= 0, "提示「金币不足」")
	# 给够金币再买
	main.coins = 100
	main.hud.set_coins(100)
	p.position = Vector3(0.0, 0.0, 5.0)
	await create_timer(0.8).timeout
	p.hp = 40.0
	var coins_buy: int = main.coins
	p.position = Vector3(heal_item.position.x, 0.0, heal_item.position.z + 0.5)
	await _wait(4)
	_check(bool(heal_item.get_meta("sold")) == true, "金币足够时走到「治疗药水」前自动购买")
	_check(main.coins == coins_buy - 12, "购买扣除 12 金币（%d → %d）" % [coins_buy, main.coins])
	_check(absf(p.hp - 70.0) < 0.01, "治疗药水回复 30 生命（40 → %.0f）" % p.hp)
	var dmg_before: float = p.damage
	p.position = Vector3(dmg_item.position.x, 0.0, dmg_item.position.z + 0.5)
	await _wait(4)
	_check(bool(dmg_item.get_meta("sold")) == true and absf(p.damage - (dmg_before + 3.0)) < 0.01, "购买「锋利剑刃」攻击力 +3（%.0f → %.0f）" % [dmg_before, p.damage])

	# ============================================================ 9) BOSS 房（第 1 小层：小BOSS）→ 强化 → 下一小层
	print("9) BOSS 房（第 1 小层：小BOSS）→ 三选一强化 → 第 2 小层")
	main._enter_room(main.dungeon.boss_cell, "")
	await _wait(3)
	var bosses: Array = get_nodes_in_group("enemies")
	_check(bosses.size() == 1, "BOSS 房只有 1 只敌人")
	var boss = bosses[0] if bosses.size() > 0 else null
	var theme1: Dictionary = WorldData.theme_of(1)
	_check(boss != null and boss.is_miniboss and not boss.is_boss and not boss.is_big_boss, "第 1 小层 BOSS 是小BOSS（精英）")
	_check(boss != null and boss.display_name == theme1["miniboss"]["name"], "小BOSS 名字为「%s」" % theme1["miniboss"]["name"])
	_check(main.hud._enemies_label.text.find("小BOSS") >= 0, "HUD 显示小BOSS 名字（%s）" % main.hud._enemies_label.text)
	_check(main.dungeon.rooms[main.dungeon.boss_cell]["cleared"] == false, "BOSS 房未清空时门是封锁的")
	var coins_k: int = main.coins
	boss.take_damage(9999999.0)
	await process_frame
	_check(main.state == PState.REWARD, "击败 BOSS 后进入 REWARD 状态")
	_check(main.coins == coins_k + _with_mult(p, 8), "小BOSS 掉落 8 金币")
	await create_timer(0.75).timeout
	_check(main.hud._reward_layer.visible and main.hud._reward_box.get_child_count() == 3 and main.hud._reward_cards.size() == 3, "海克斯三选一面板出现 3 张卡片")
	var hex_ids: Array = []
	for h in main._reward_hexes:
		hex_ids.append(String(h["id"]))
	_check(hex_ids.size() == 3 and not (hex_ids[0] == hex_ids[1] or hex_ids[1] == hex_ids[2] or hex_ids[0] == hex_ids[2]), "3 个海克斯互不重复（%s）" % ", ".join(hex_ids))
	_check(main._reward_refreshed == [false, false, false], "3 张卡片初始都还没刷新")
	var card0: Dictionary = main.hud._reward_cards[0]
	_check((card0["tier_label"] as Label).text.find(Hexes.tier_name(int(main._reward_hexes[0]["tier"]))) >= 0, "卡片上显示档位标签（%s）" % (card0["tier_label"] as Label).text)
	_check((card0["refresh_btn"] as Button).text.find("1") >= 0 and not (card0["refresh_btn"] as Button).disabled, "每张卡都有「刷新（剩 1 次）」按钮")
	# 刷新第 1 张
	var id_before: String = String(main._reward_hexes[0]["id"])
	var tier_before: int = int(main._reward_hexes[0]["tier"])
	main._on_reward_refresh(0)
	await process_frame
	var id_after: String = String(main._reward_hexes[0]["id"])
	_check(main._reward_refreshed == [true, false, false], "刷新第 1 张：只有第 1 格被标记为已刷新")
	_check(id_after != id_before and not hex_ids.slice(1, 3).has(id_after), "刷新后换成了新海克斯且不与另两张重复（%s → %s）" % [id_before, id_after])
	_check(int(main._reward_hexes[0]["tier"]) >= tier_before, "刷新不会降档（%s → %s）" % [Hexes.tier_name(tier_before), Hexes.tier_name(int(main._reward_hexes[0]["tier"]))])
	var rb0: Button = main.hud._reward_cards[0]["refresh_btn"]
	_check(rb0.disabled and rb0.text == "已刷新", "刷新后第 1 张的按钮变成「已刷新」并禁用")
	_check((main.hud._reward_cards[0]["name_label"] as Label).text == String(main._reward_hexes[0]["name"]), "卡片名称同步成刷新后的海克斯（%s）" % String(main._reward_hexes[0]["name"]))
	main._on_reward_refresh(0)
	await process_frame
	_check(String(main._reward_hexes[0]["id"]) == id_after, "第 1 张不能刷新第二次")
	var id1_before: String = String(main._reward_hexes[1]["id"])
	main._on_reward_refresh(1)
	await process_frame
	_check(main._reward_refreshed == [true, true, false] and String(main._reward_hexes[1]["id"]) != id1_before and String(main._reward_hexes[1]["id"]) != id_after and String(main._reward_hexes[1]["id"]) != String(main._reward_hexes[2]["id"]), "第 2 张也能单独刷新一次，且不与第 1、3 张重复")
	_check(not (main.hud._reward_cards[2]["refresh_btn"] as Button).disabled and main._reward_refreshed[2] == false, "第 3 张仍保留自己的 1 次刷新机会")
	var chosen_name: String = String(main._reward_hexes[0]["name"])
	var stats_before: Array = _hex_stats(p)
	main._on_reward_chosen(0)
	await process_frame
	await physics_frame
	_check(_hex_stats_changed(stats_before, _hex_stats(p)), "选中的海克斯「%s」已作用到玩家身上" % chosen_name)
	_check(main.floor_num == 2 and main.state == PState.PLAYING, "选完海克斯进入第 2 小层")
	_check(main.current_cell == main.dungeon.start_cell, "新小层从起点房开始")
	_check(main.player == p and p.alive, "玩家带着海克斯进入下一小层（同一个人物）")

	# ============================================================ 10) 第 3 小层大BOSS → 下一大层
	print("10) 第 3 小层大BOSS → 进入下一大层（精灵之森）")
	main.floor_num = 3
	main._build_floor()
	await _wait(3)
	_check(main.hud._floor_label.text.find("王国") >= 0 and main.hud._floor_label.text.find("小层 3/3") >= 0, "第 3 层仍属王国，是小层 3/3")
	main._enter_room(main.dungeon.boss_cell, "")
	await _wait(3)
	var big_bosses: Array = get_nodes_in_group("enemies")
	var b3 = big_bosses[0] if big_bosses.size() > 0 else null
	_check(b3 != null and b3.is_big_boss and b3.is_boss and not b3.is_miniboss, "第 3 小层 BOSS 是大BOSS")
	_check(b3 != null and b3.display_name == theme1["boss"]["name"], "大BOSS 名字为「%s」" % theme1["boss"]["name"])
	_check(main.hud._enemies_label.text.find("大BOSS") >= 0, "HUD 显示大BOSS 名字")
	_check(b3 != null and b3.max_hp > 280.0 * (1.0 + 0.22 * 2.0), "大BOSS 血量高于普通 Boss（%.0f）" % (b3.max_hp if b3 != null else 0.0))
	b3.take_damage(99999999.0)
	await process_frame
	await create_timer(0.75).timeout
	main._on_reward_chosen(0)
	await process_frame
	await physics_frame
	_check(main.floor_num == 4, "打完大层最后大BOSS 进入第 4 层")
	_check(main.hud._floor_label.text.find("精灵之森") >= 0 and main.hud._floor_label.text.find("小层 1/3") >= 0, "第 4 层进入第 2 大层「精灵之森 · 小层 1/3」")
	_check(main.state == PState.PLAYING and main.dungeon.rooms[main.current_cell]["type"] == "start", "新大层生成新地图并从起点房开始")

	# ============================================================ 11) 主题敌人池
	print("11) 主题敌人池：矮人国（第 8 层）")
	main.floor_num = 8
	main._build_floor()
	await _wait(3)
	_check(main.hud._floor_label.text.find("矮人国") >= 0 and main.hud._floor_label.text.find("小层 2/3") >= 0, "第 8 层 = 矮人国 · 小层 2/3")
	var bcell8: Vector2i = _battle_cell(main.dungeon)
	main._enter_room(bcell8, "")
	await _wait(3)
	var pool8: Array = WorldData.theme_of(8)["pool"]
	var pool_ok := get_nodes_in_group("enemies").size() > 0
	for e in get_nodes_in_group("enemies"):
		if not pool8.has(e.kind):
			pool_ok = false
		if e.tint == Color.WHITE:
			pool_ok = false
	_check(pool_ok, "矮人国战斗房的敌人来自本主题敌人池且带主题染色")

	# ============================================================ 12) 死亡 → 结算 → 重新选武器
	print("12) 死亡结算 → 重新回到武器选择")
	p._invuln = 0.0
	p.revive_charges = 0   # 前面随机选到的海克斯可能是「不死鸟之羽」，这里要测死亡结算，固定清掉复活次数
	p.take_damage(99999.0, "red")
	await process_frame
	_check(main.state == PState.GAME_OVER, "玩家死亡后进入 GAME_OVER")
	_check(main.hud._over_layer.visible and main.hud._over_title.text == "你倒下了", "结算面板显示「你倒下了」")
	main._show_weapon_select()
	await process_frame
	_check(main.state == PState.WEAPON_SELECT and main.dungeon == null, "重新开始回到武器选择并清空地图")
	_check(main.hud._minimap.dungeon == null, "小地图随之清空")
	main._on_weapon_chosen("sword")
	await process_frame
	await physics_frame
	_check(main.floor_num == 1 and main.coins == 0 and main.kills == 0 and main.state == PState.PLAYING, "重新开局：第 1 层、0 金币、0 击杀")
	p = main.player
	p._invuln = 999.0

	# ============================================================ 13) 第 15 层大BOSS → 通关结算
	print("13) 第 5 大层（魔王城）第 3 小层大BOSS → 通关结算")
	main.floor_num = WorldData.total_floors()
	main._build_floor()
	await _wait(3)
	_check(main.hud._floor_label.text.find("魔王城") >= 0 and main.hud._floor_label.text.find("小层 3/3") >= 0, "第 15 层 = 魔王城 · 小层 3/3")
	main._enter_room(main.dungeon.boss_cell, "")
	await _wait(3)
	var final_b = get_nodes_in_group("enemies")[0]
	var theme5: Dictionary = WorldData.theme_of(15)
	_check(final_b.is_big_boss and final_b.display_name == theme5["boss"]["name"], "最终 BOSS 是「%s」" % theme5["boss"]["name"])
	final_b.take_damage(999999999.0)
	await process_frame
	await create_timer(0.75).timeout
	_check(main.state == PState.REWARD and main.hud._reward_cards.size() == 3, "击败最终 BOSS 后出现海克斯三选一")
	main._on_reward_chosen(0)
	await process_frame
	_check(main.state == PState.GAME_OVER, "选完海克斯后本局结束")
	_check(main.hud._over_layer.visible and main.hud._over_title.text.find("通关") >= 0, "结算面板显示「通关」（%s）" % main.hud._over_title.text)

	# ============================================================ 14) 海克斯效果逐项生效 + 不死鸟之羽复活
	print("14) 海克斯效果生效检查 + 不死鸟之羽复活")
	p = main.player
	var d0: float = p.damage
	var as0: float = p.attack_speed
	Hexes.apply(p, "g_temper")
	_check(absf(p.damage - d0 * 1.3) < 0.01 and absf(p.attack_speed - as0 * 1.25) < 0.01, "「千锤百炼」攻击力 +30%、攻速 +25%")
	var hp0: float = p.max_hp
	var ls0: float = p.lifesteal
	Hexes.apply(p, "g_vampire")
	_check(absf(p.max_hp - (hp0 + 30.0)) < 0.01 and absf(p.lifesteal - (ls0 + 0.25)) < 0.01, "「血族君主」最大生命 +30、吸血 +25%")
	var ul0: float = p.ult_mult
	Hexes.apply(p, "g_ember")
	_check(absf(p.ult_mult - ul0 * 1.8) < 0.01, "「余烬之怒」大招伤害 +80%")
	var am0: float = p.attack_mult
	Hexes.apply(p, "g_master")
	_check(absf(p.attack_mult - am0 * 1.25) < 0.01, "「剑圣真意」所有伤害 +25%")
	var d1: float = p.damage
	Hexes.apply(p, "b_sharp")
	_check(absf(p.damage - d1 * 1.15) < 0.01, "「锐锋」攻击力 +15%")
	var cm0: float = p.counter_mult
	var ct0: float = p.counter_time_max
	Hexes.apply(p, "p_guard")
	_check(absf(p.counter_mult - (cm0 + 0.5)) < 0.01 and absf(p.counter_time_max - (ct0 + 0.6)) < 0.01, "「铁壁」防反倍率 +0.5、防反时间 +0.6 秒")
	var sm0: float = p.special_mult
	var sc0: float = p.special_cost_mult
	Hexes.apply(p, "p_slash")
	_check(absf(p.special_mult - sm0 * 1.3) < 0.01 and absf(p.special_cost_mult - sc0 * 0.8) < 0.01, "「剑气专精」特攻伤害 +30%、蓝耗 -20%")
	var rc0: int = p.revive_charges
	Hexes.apply(p, "g_phoenix")
	_check(p.revive_charges == rc0 + 1, "「不死鸟之羽」复活次数 +1")
	# 复活：致命伤害触发一次
	main.state = PState.PLAYING
	main.hud.hide_game_over()
	p.revive_charges = 1
	p.hp = 10.0
	p._invuln = 0.0
	p.take_damage(999999.0, "red")
	await process_frame
	_check(p.alive and main.state == PState.PLAYING and p.hp >= p.max_hp * 0.45 and p.hp <= p.max_hp * 0.6, "致命伤害触发「不死鸟之羽」：以约 50%% 生命复活（hp=%.0f / %.0f）" % [p.hp, p.max_hp])
	_check(p.revive_charges == 0, "复活后消耗一次次数")
	p._invuln = 0.0
	p.take_damage(999999.0, "red")
	await process_frame
	_check(main.state == PState.GAME_OVER and main.hud._over_title.text == "你倒下了", "复活次数用完后再次致命伤害才死亡")

	print("")
	print("测试结果：%d 项通过，%d 项失败" % [_passed, _failed])
	SaveData.delete_save()
	quit(0 if _failed == 0 else 1)