extends SceneTree
## 无头流程自检（B 版：战斗系统）：
## 开局五选一武器（含锁定）→ 蓝条 / 能量条 → 普攻攒能量与打击反馈 → 特攻扣蓝 →
## 防御挡蓝光 / 红光掉血 / 防反 → 五把武器的普攻·特攻·大招 → 敌人蓄力→红/蓝闪光→出招状态机 →
## 清空房间三选一 → 进下一层 → 死亡结算 → 重新回到武器选择
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/flow_test.gd

const WeaponsPath := "res://scripts/weapons.gd"
const PROJ_SCRIPT := "res://scripts/player_projectile.gd"
const AOE_SCRIPT := "res://scripts/aoe_burst.gd"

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


func _tap(action: String, frames: int = 2) -> void:
	Input.action_press(action)
	for i in frames:
		await physics_frame
	Input.action_release(action)


func _fx_count(main, script_path: String) -> int:
	var n := 0
	var sc = load(script_path)
	for c in main.fx.get_children():
		if c.get_script() == sc:
			n += 1
	return n


func _fx_labels(main) -> int:
	var n := 0
	for c in main.fx.get_children():
		if c is Label3D:
			n += 1
	return n


func _clear_enemies(main) -> void:
	for e in get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.queue_free()
	await process_frame
	await process_frame
	await physics_frame


## 测试用的木桩敌人：血厚；passive=true 时站桩不出招，false 时保持正常 AI（用于测试敌人状态机）
func _dummy(main, kind: int, pos: Vector3, passive: bool = true):
	var EnemyScene = load("res://scenes/enemy.tscn")
	var e = EnemyScene.instantiate()
	e.setup(kind, 1)
	e.projectile_parent = main.fx
	e.max_hp = 999999.0
	e.hp = 999999.0
	if passive:
		e.speed = 0.0
		e._attack_cd = 9999.0
	e.position = pos
	main.enemies_root.add_child(e)
	return e


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5:
		await process_frame
	var main = current_scene
	var Weapons = load(WeaponsPath)
	var PState = main.State

	# ============================================================ 0) 场景结构 + 开局武器选择
	print("0) 2.5D 场景结构 + 开局五选一武器")
	_check(main is Node3D, "主场景根节点是 Node3D")
	_check(main.get_node_or_null("Camera") is Camera3D, "场景里有 Camera3D 相机")
	_check(main.get_node_or_null("Sun") is DirectionalLight3D, "场景里有方向光源")
	_check(main.get_node_or_null("Floor") is MeshInstance3D, "场景里有 3D 地板")
	_check(main.state == PState.WEAPON_SELECT, "进入游戏先处于 WEAPON_SELECT 状态")
	_check(main.player == null, "选武器前不生成玩家")
	_check(main.hud._weapon_layer.visible, "武器选择面板已显示")
	_check(main.hud._weapon_box.get_child_count() == 5, "面板中有 5 把武器")
	var locked_count := 0
	for b in main.hud._weapon_box.get_children():
		if b.disabled:
			locked_count += 1
	_check(locked_count == 4, "未解锁的 4 把武器显示为锁定（灰色不可点）")
	_check(Weapons.is_unlocked("sword") and not Weapons.is_unlocked("dual"), "初始只解锁祖传宝剑")
	var items = Weapons.list_for_select()
	_check(items.size() == 5 and items[0]["id"] == "sword", "武器列表顺序以祖传宝剑开头")
	_check(items[0]["special_mp"] > 0 and items[0]["ult_name"] != "", "武器列表带特攻蓝耗与大招名")

	# 按键盘 2（未解锁的双刀）应无效
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_2
	main._unhandled_input(ev)
	await process_frame
	_check(main.state == PState.WEAPON_SELECT, "锁定武器无法被选择")
	# 按键盘 1 选择祖传宝剑
	var ev1 := InputEventKey.new()
	ev1.pressed = true
	ev1.keycode = KEY_1
	main._unhandled_input(ev1)
	await process_frame
	await physics_frame
	_check(main.state == PState.PLAYING, "按 1 选择祖传宝剑后进入 PLAYING")
	_check(not main.hud._weapon_layer.visible, "选择后武器面板隐藏")
	_check(main.player != null and main.player.weapon_id == "sword", "玩家装备了祖传宝剑")
	_check(main.get_tree().get_first_node_in_group("player") == main.player, "玩家已加入 player 组")

	# ============================================================ 1) 开局状态与 HUD
	print("1) 开局状态与三条属性条")
	_check(main.floor_num == 1 and main.kills == 0, "从第 1 层、0 击杀开始")
	_check(get_nodes_in_group("enemies").size() == 4, "第 1 层生成 4 只敌人")
	_check(main.player.alive and main.player.hp == main.player.max_hp, "玩家满血存活")
	_check(absf(main.player.position.y) < 0.01, "玩家站在地面上（y = 0）")
	_check(main.hud._hp_bar.value == main.player.max_hp, "HUD 血条显示满血")
	_check(main.hud._mp_bar.max_value == 60.0 and main.hud._mp_bar.value == 60.0, "HUD 蓝条初始 60 / 60")
	_check(main.hud._energy_bar.max_value == 100.0 and main.hud._energy_bar.value == 0.0, "HUD 能量条初始 0 / 100")
	_check(main.hud._weapon_label.text.find("剑气斩") >= 0, "HUD 显示当前武器与特攻名")
	_check(main.player.get_node_or_null("Sprite") is Sprite3D, "玩家外观是 Sprite3D 精灵")
	_check(main.player.get_node("Sprite").billboard == BaseMaterial3D.BILLBOARD_ENABLED, "玩家精灵开启公告板（始终朝向相机）")

	# ============================================================ 2) 移动 / 闪避 / 墙
	print("2) 玩家移动与闪避")
	await _clear_enemies(main)
	main._enemies_alive = 0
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
	await _wait(12)
	main.player.position = Vector3(-13.0, 0.0, 0.0)
	Input.action_press("move_left")
	for i in 60:
		await physics_frame
	Input.action_release("move_left")
	_check(main.player.position.x < -13.3 and main.player.position.x > -14.0, "左墙挡住玩家（x = %.2f）" % main.player.position.x)
	main.player.position = Vector3.ZERO
	await _wait(20)

	# ============================================================ 3) 防御 / 防反
	print("3) 防御：只能挡蓝光，挡下后触发防反")
	var p = main.player
	p.hp = p.max_hp
	p.energy = 0.0
	p._invuln = 0.0
	Input.action_press("guard")
	await _wait(2)
	_check(p.is_guarding, "按住防御键进入防御姿态")
	var hp0: float = p.hp
	p.take_damage(10.0, "blue")
	_check(p.hp == hp0, "防御姿态下蓝光攻击不掉血")
	_check(p.counter_ready(), "成功格挡后进入防反状态")
	_check(p.energy >= 15.0, "成功格挡回复能量（%.0f）" % p.energy)
	p._invuln = 0.0
	p.take_damage(10.0, "red")
	_check(absf(p.hp - (hp0 - 10.0)) < 0.01, "防御姿态挡不住红光（掉 10 血）")
	Input.action_release("guard")
	await _wait(2)
	_check(not p.is_guarding, "松开防御键退出防御姿态")
	await _wait(40)
	p.hp = p.max_hp
	p._invuln = 0.0

	# ============================================================ 4) 普攻：能量增长 + 打击反馈（飘字 / 屏震）
	print("4) 普攻命中：能量增长 + 伤害飘字 + 屏幕震动")
	var dummy = _dummy(main, 0, Vector3(1.3, 0.0, 0.0))
	main._enemies_alive = 1
	p.position = Vector3.ZERO
	p.debug_aim = Vector3.RIGHT
	p._invuln = 999.0
	p.energy = 0.0
	p.mp = p.max_mp
	p._attack_cd = 0.0
	var hp_a: float = dummy.hp
	await _tap("attack")
	await _wait(3)
	_check(dummy.hp < hp_a, "普攻挥砍命中木桩（%.0f → %.0f）" % [hp_a, dummy.hp])
	_check(p.energy > 0.0, "普攻命中积攒能量（%.0f）" % p.energy)
	_check(main.hud._energy_bar.value == p.energy, "HUD 能量条同步更新")
	_check(_fx_labels(main) > 0, "出现伤害飘字")
	_check(main._shake_t > 0.0, "命中触发了镜头震动")
	await _wait(50)

	# 防反加重：防反状态下一次普攻伤害 ×1.8
	p._counter_time = 1.4
	p._attack_cd = 0.0
	p._combo_idx = 0
	dummy.position = Vector3(1.3, 0.0, 0.0)
	dummy._knock = Vector3.ZERO
	await _wait(1)
	var hp_b: float = dummy.hp
	Input.action_press("attack")
	await _wait(2)
	Input.action_release("attack")
	await _wait(3)
	var dealt_counter: float = hp_b - dummy.hp
	_check(dealt_counter > p.damage * 1.5, "防反状态下普攻伤害提升（%.1f，基础 %.0f）" % [dealt_counter, p.damage])
	_check(not p.counter_ready(), "防反状态用掉后清除")
	await _wait(30)

	# ============================================================ 5) 特攻扣蓝
	print("5) 特攻：消耗蓝条并放出剑气")
	p.mp = p.max_mp
	p._special_cd = 0.0
	var mp_before: float = p.mp
	await _tap("special_attack", 1)
	await _wait(1)
	_check(p.mp <= mp_before - 20.0 + 1.0, "特攻扣除 20 蓝（%.1f → %.1f）" % [mp_before, p.mp])
	_check(_fx_count(main, PROJ_SCRIPT) >= 1, "剑气斩生成了玩家投射物")
	_check(main.hud._mp_bar.value <= 40.5, "HUD 蓝条同步下降")
	p.mp = 5.0
	p._special_cd = 0.0
	await _tap("special_attack", 1)
	await _wait(1)
	_check(p.mp <= 5.5, "蓝不够时放不出特攻")
	await _wait(40)

	# ============================================================ 6) 五把武器：普攻 / 特攻 / 大招
	print("6) 五把武器的普攻、特攻、大招")
	var weapon_ok := {"normal": 0, "special": 0, "ult": 0}
	for wid in Weapons.ORDER:
		Weapons.unlock(wid)
		main.start_run(wid)
		await process_frame
		await physics_frame
		p = main.player
		p._invuln = 999.0
		p.debug_aim = Vector3.RIGHT
		await _clear_enemies(main)
		main._enemies_alive = 1
		dummy = _dummy(main, 0, Vector3(1.3, 0.0, 0.0))

		# --- 普攻 ---
		p.energy = 0.0
		p.mp = p.max_mp
		p._attack_cd = 0.0
		var hp_n: float = dummy.hp
		await _tap("attack")
		await _wait(30)
		if dummy.hp < hp_n and p.energy > 0.0:
			weapon_ok["normal"] += 1
		else:
			print("    [%s] 普攻未生效：hp %.1f→%.1f energy %.1f" % [wid, hp_n, dummy.hp, p.energy])

		# --- 特攻 ---
		p.position = Vector3.ZERO
		p.mp = p.max_mp
		p._special_cd = 0.0
		p._attack_cd = 999.0
		dummy.position = Vector3(1.3, 0.0, 0.0)
		dummy._knock = Vector3.ZERO
		await _wait(1)
		var sp_cost: float = float(p.weapon["special"]["mp"])
		await _tap("special_attack", 1)
		await _wait(2)
		var sp_fx: int = _fx_count(main, PROJ_SCRIPT) + _fx_count(main, AOE_SCRIPT)
		var mp_low: bool = p.mp <= p.max_mp - sp_cost + 3.0
		if mp_low and sp_fx >= 1:
			weapon_ok["special"] += 1
		else:
			print("    [%s] 特攻未生效：mp %.1f（应≈%.0f） fx=%d" % [wid, p.mp, p.max_mp - sp_cost, sp_fx])
		await _wait(10)

		# --- 大招 ---
		p.position = Vector3.ZERO
		p._attack_cd = 999.0
		p.energy = 100.0
		dummy.position = Vector3(1.3, 0.0, 0.0)
		dummy._knock = Vector3.ZERO
		dummy._knock = Vector3.ZERO
		await _wait(1)
		var hp_u: float = dummy.hp
		await _tap("ultimate", 1)
		await _wait(2)
		var ult_fx: int = _fx_count(main, AOE_SCRIPT)
		var e_after: float = p.energy
		await _wait(80)
		var u_dealt: float = hp_u - dummy.hp
		if ult_fx >= 1 and e_after <= 5.0 and u_dealt > 0.0:
			weapon_ok["ult"] += 1
		else:
			print("    [%s] 大招未生效：fx=%d energy=%.1f dmg=%.1f" % [wid, ult_fx, e_after, u_dealt])
		print("  · %s 完成（普攻/特攻/大招）" % p.weapon["name"])

	_check(weapon_ok["normal"] == 5, "五把武器的普攻都能生效（%d/5）" % weapon_ok["normal"])
	_check(weapon_ok["special"] == 5, "五把武器的特攻都扣蓝并放出效果（%d/5）" % weapon_ok["special"])
	_check(weapon_ok["ult"] == 5, "五把武器的大招都清空能量并造成伤害（%d/5）" % weapon_ok["ult"])

	# ============================================================ 7) 敌人状态机
	print("7) 敌人状态机：蓄力闪红/蓝光 → 出招（每种敌人至少 1 红 1 蓝）")
	main.start_run("sword")
	await process_frame
	await physics_frame
	p = main.player
	await _clear_enemies(main)
	p.position = Vector3.ZERO
	p._invuln = 999.0
	var spots := [Vector3(3.2, 0, 0), Vector3(-3.2, 0, 0), Vector3(0, 0, 3.2), Vector3(0, 0, -3.2), Vector3(2.6, 0, 2.6)]
	var kinds := [0, 1, 2, 3, 4]   # SLIME BAT MAGE BRUTE BOSS
	var pack: Array = []
	for i in kinds.size():
		pack.append(_dummy(main, kinds[i], spots[i], false))
	main._enemies_alive = 5
	var seen := {}
	var saw_windup := {}
	var saw_strike := {}
	for i in 760:
		await physics_frame
		for e in pack:
			if not is_instance_valid(e):
				continue
			if e.state == e.State.WINDUP:
				seen["%d_%s" % [e.kind, e.attack_color]] = true
				saw_windup[e.kind] = true
			if e.state == e.State.STRIKE:
				saw_strike[e.kind] = true
	var names := ["史莱姆", "蝙蝠", "法师", "蛮兽", "Boss"]
	var red_blue_ok := 0
	for i in kinds.size():
		var has_red: bool = seen.has("%d_red" % kinds[i])
		var has_blue: bool = seen.has("%d_blue" % kinds[i])
		var strikes: int = pack[i].strikes_done if is_instance_valid(pack[i]) else -1
		print("    %s：红光=%s 蓝光=%s 出招次数=%d" % [names[i], has_red, has_blue, strikes])
		if has_red and has_blue and strikes >= 2:
			red_blue_ok += 1
	_check(red_blue_ok == 5, "5 种敌人都出现过红/蓝蓄力闪光并各自出过招（%d/5）" % red_blue_ok)
	_check(saw_windup.size() == 5 and saw_strike.size() == 5, "5 种敌人都进入过 WINDUP 和 STRIKE 状态")

	# ============================================================ 8) 清空房间 → 三选一 → 下一层
	print("8) 清空房间后出现三选一，选择后进入下一层")
	main.start_run("sword")
	await process_frame
	await physics_frame
	p = main.player
	_check(main.floor_num == 1 and main.kills == 0, "新一局回到第 1 层、0 击杀")
	_check(get_nodes_in_group("enemies").size() == 4, "第 1 层生成 4 只敌人")
	for e in get_nodes_in_group("enemies"):
		e.take_damage(99999.0)
	await create_timer(0.75).timeout
	_check(main.state == PState.REWARD, "全部击杀后进入 REWARD 状态")
	_check(main.hud._reward_layer.visible, "强化选择面板已显示")
	_check(main.hud._reward_box.get_child_count() == 3, "面板里有 3 个选项")
	var dmg_before: float = p.damage
	main._on_reward_chosen(0)
	await process_frame
	_check(main.floor_num == 2, "层数 +1（当前第 %d 层）" % main.floor_num)
	_check(not main.hud._reward_layer.visible, "选择后强化面板隐藏")
	_check(get_nodes_in_group("enemies").size() > 0, "新一层重新生成敌人")
	_check(p.damage >= dmg_before, "强化已作用到玩家属性")

	print("8b) 第 5 层为 Boss 层")
	main.floor_num = 5
	main._build_floor()
	var has_boss := false
	for e in get_nodes_in_group("enemies"):
		if e.is_boss:
			has_boss = true
	_check(has_boss, "第 5 层刷出 Boss")
	_check(main.get_node("Obstacles").get_child_count() >= 2, "每层都有随机岩石")

	# ============================================================ 9) 死亡 → 结算 → 重新选武器
	print("9) 玩家死亡进入结算，重新开始时回到武器选择")
	p._invuln = 0.0
	p.take_damage(99999.0, "red")
	await process_frame
	_check(main.state == PState.GAME_OVER, "玩家死亡后进入 GAME_OVER")
	_check(main.hud._over_layer.visible, "结算面板已显示")
	main._show_weapon_select()
	await process_frame
	_check(main.state == PState.WEAPON_SELECT and main.hud._weapon_layer.visible, "重新开始回到开局武器选择")
	_check(main.hud._weapon_box.get_child_count() == 5, "武器选择面板重新显示 5 把武器")
	Weapons.unlocked.clear()   # 还原初始解锁状态：只保留祖传宝剑
	Weapons.unlocked.append("sword")
	main.hud.show_weapon_select(Weapons.list_for_select())
	main._on_weapon_chosen("sword")
	await process_frame
	await physics_frame
	_check(main.state == PState.PLAYING and main.floor_num == 1 and main.kills == 0, "选武器后回到第 1 层")
	_check(main.player.alive and main.player.max_hp == 100.0 and main.player.weapon_id == "sword", "新一局玩家属性重置")

	print("")
	print("测试结果：%d 项通过，%d 项失败" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)