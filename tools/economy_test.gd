extends SceneTree
## F 部分自检（金币经济串联 + 回归）：配置表 → 局内金币来源（击杀 / 清房 / 宝箱 / 首通 / 通关）→ 局内商店消费 →
## 金币明细与结算入账 → 局外消费与金币守恒 → 存档往返
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/economy_test.gd
## 全程使用独立临时存档 user://econ_test_save.json，绝不触碰玩家真实存档 user://save.json

const SAVE_TMP := "user://econ_test_save.json"

var _passed := 0
var _failed := 0
var Economy
var SaveData
var HubData
var Weapons


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, name: String) -> void:
	if cond:
		_passed += 1
		print("  PASS  ", name)
	else:
		_failed += 1
		print("  FAIL  ", name)


func _wait(n: int) -> void:
	for i in n:
		await physics_frame


func _find_cell(dungeon, type_name: String) -> Vector2i:
	for c in dungeon.rooms.keys():
		if dungeon.rooms[c]["type"] == type_name:
			return c
	return Vector2i(999, 999)


func _find_shop_item(id: String):
	for n in get_nodes_in_group("shop_item"):
		var offer: Dictionary = n.get_meta("offer")
		if String(offer["id"]) == id:
			return n
	return null


func _btn_texts(hud) -> Array:
	var out: Array = []
	for c in hud._dialog_box.get_children():
		if c is Button:
			out.append(c.text)
	return out


func _find_interactable(hub, kind: String, key: String = "", value: String = "") -> Dictionary:
	for it in hub._interactables:
		if String(it["kind"]) != kind:
			continue
		if key != "" and String(it["data"].get(key, "")) != value:
			continue
		return it
	return {}


func _interact_at(hub, it: Dictionary) -> void:
	hub._avatar.position = Vector3(it["pos"].x, 0.0, it["pos"].z)
	hub._update_focus()
	hub._try_interact()


## 把随机海克斯三选一换成固定的一张（b_sharp：攻击力 +15%，不影响金币），让断言可确定
func _force_reward(main, hex_id: String) -> void:
	main._reward_hexes.clear()
	main._reward_hexes.append({"id": hex_id})
	main._reward_refreshed.clear()
	main._reward_refreshed.append(false)


func _sum_sources(main) -> int:
	var s := 0
	for k in main.coin_sources.keys():
		s += int(main.coin_sources[k])
	return s


func _run() -> void:
	Economy = load("res://scripts/economy.gd")
	SaveData = load("res://scripts/save_data.gd")
	HubData = load("res://scripts/hub_data.gd")
	Weapons = load("res://scripts/weapons.gd")
	SaveData.path = SAVE_TMP
	SaveData.delete_save()

	# ================================================================ 1. 配置表
	print("[1] 金币配置表 economy.gd")
	_check(Economy.kill_coins(1) == 2 and Economy.kill_coins(4) == 3 and Economy.kill_coins(7) == 4 and Economy.kill_coins(10) == 5 and Economy.kill_coins(13) == 6, "普通敌人掉币随大层递增：2/3/4/5/6")
	_check(Economy.kill_coins(1, true, false) == 8 and Economy.kill_coins(15, false, true) == 15, "小BOSS 掉 8、大BOSS 掉 15（不随层数变）")
	_check(Economy.room_clear_bonus(1) == 3 and Economy.room_clear_bonus(3) == 3 and Economy.room_clear_bonus(4) == 4 and Economy.room_clear_bonus(15) == 7, "清房奖励 = 2 + 大层：第 1~5 大层 3/4/5/6/7")
	_check(Economy.first_clear_bonus(1) == 30 and Economy.first_clear_bonus(3) == 90 and Economy.first_clear_bonus(5) == 150 and Economy.first_clear_bonus(9) == 150, "大层首通奖励 = 30 × 大层（最多第 5 层 150）")
	_check(Economy.TREASURE_COINS == 15 and Economy.VICTORY_BONUS == 150, "宝箱结晶 15、通关奖励 150")
	_check(Economy.SHOP_OFFERS.size() == 3, "局内商店 3 件商品")
	var offer_ok := true
	var ids: Array = []
	for o in Economy.SHOP_OFFERS:
		ids.append(String(o["id"]))
		if int(o["price"]) <= 0 or float(o.get("amount", 0.0)) <= 0.0:
			offer_ok = false
	_check(offer_ok and ids == ["heal", "damage", "max_hp"], "商品 id 为 heal/damage/max_hp，价格与效果数值都为正")
	_check(int(Economy.shop_offer("heal")["price"]) == 12 and int(Economy.shop_offer("damage")["price"]) == 18 and int(Economy.shop_offer("max_hp")["price"]) == 15, "商品价格：药水 12 / 剑刃 18 / 体魄 15")
	_check(Economy.shop_offer("nope").is_empty(), "找不到的商品返回空字典")
	# 局外价格表也检查一遍（串联：局内赚的金币能在局外花掉）
	var npc_ok := true
	for d in HubData.NPCS:
		if String(d["kind"]) == "upgrade":
			var costs: Array = d["costs"]
			if costs.size() != int(d["max_level"]):
				npc_ok = false
			for i in range(1, costs.size()):
				if int(costs[i]) <= int(costs[i - 1]):
					npc_ok = false
		elif String(d["kind"]) == "shop":
			if int(d["price"]) <= 0:
				npc_ok = false
	_check(npc_ok, "局外 NPC 成长价格逐级递增且档数 = 最大等级；商品价格为正")
	_check(int(HubData.npc("merchant")["price"]) == 80 and int(HubData.npc("blacksmith")["costs"][0]) == 20, "局外定价：双刀 80 金、铁匠第一级 20 金")

	# ================================================================ 2. 局内金币来源
	print("[2] 局内金币来源")
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5:
		await process_frame
	var main = current_scene
	var MState = main.State
	main._on_weapon_chosen("sword")
	for i in 3:
		await process_frame
	var p = main.player
	p._invuln = 999.0
	var injected: int = 0      # 测试里手动塞进 main.coins 的金币（不属于任何来源，用于凑钱测商店）
	_check(main.coins == 0 and _sum_sources(main) == 0 and main.coins_spent == 0, "开局：0 金币、明细全 0、未花费")
	_check(p.coin_mult == 1.0, "开局没有金币倍率（coin_mult = 1）")

	# 战斗房：击杀掉币 + 首次清房奖励
	var bcell: Vector2i = _find_cell(main.dungeon, "battle")
	main._enter_room(bcell, "N")
	await _wait(4)
	var n_enemies: int = get_nodes_in_group("enemies").size()
	_check(n_enemies > 0, "进入战斗房，刷出 %d 个敌人" % n_enemies)
	for e in get_nodes_in_group("enemies"):
		e.take_damage(999999.0)
	await _wait(4)
	var kc: int = Economy.kill_coins(1)
	var rc: int = Economy.room_clear_bonus(1)
	_check(main.coins == n_enemies * kc + rc, "清空战斗房：%d 击杀 × %d + 清房奖励 %d = %d 金币（实际 %d）" % [n_enemies, kc, rc, n_enemies * kc + rc, main.coins])
	_check(int(main.coin_sources["kill"]) == n_enemies * kc and int(main.coin_sources["clear"]) == rc, "金币明细记账：击杀 %d、清房 %d" % [n_enemies * kc, rc])
	_check(main.hud._coins_label.text == "金币：%d" % main.coins, "HUD 金币数同步")
	_check(main.hud._prompt_label.text.find("清房奖励 +%d 金币" % rc) >= 0, "清房提示里写明清房奖励 +%d 金币" % rc)
	# 已清空的战斗房再进一次不会再给清房奖励
	var coins_after_clear: int = main.coins
	main._enter_room(main.dungeon.start_cell, "N")
	await _wait(2)
	main._enter_room(bcell, "N")
	await _wait(3)
	_check(main.coins == coins_after_clear, "重新进入已清空的战斗房不会重复发清房奖励")

	# 宝箱房：余烬结晶 +15
	var tcell: Vector2i = _find_cell(main.dungeon, "treasure")
	main._enter_room(tcell, "N")
	await _wait(3)
	_check(get_nodes_in_group("pickup").size() == 1, "宝箱房有 1 个余烬结晶")
	var c_t: int = main.coins
	p.position = Vector3(0.0, 0.0, -1.8)
	await _wait(5)
	_check(main.coins == c_t + Economy.TREASURE_COINS and int(main.coin_sources["treasure"]) == Economy.TREASURE_COINS, "拾取余烬结晶 +%d 金币并记入「宝箱」" % Economy.TREASURE_COINS)

	# 商店房：三件商品按 Economy.SHOP_OFFERS 生效、扣金币
	var scell: Vector2i = _find_cell(main.dungeon, "shop")
	main._enter_room(scell, "N")
	await _wait(4)
	var items: Array = get_nodes_in_group("shop_item")
	_check(items.size() == 3, "商店房摆出 3 件商品")
	var heal_item = _find_shop_item("heal")
	var dmg_item = _find_shop_item("damage")
	var hp_item = _find_shop_item("max_hp")
	_check(heal_item != null and dmg_item != null and hp_item != null, "三件商品 heal / damage / max_hp 都在")
	# 金币不足：买不了
	injected += 0 - main.coins
	main.coins = 0
	main.hud.set_coins(0)
	p.position = Vector3(heal_item.position.x, 0.0, heal_item.position.z + 0.5)
	await _wait(5)
	_check(not bool(heal_item.get_meta("sold")), "金币不足时治疗药水买不了")
	_check(main.hud._prompt_label.text.find("金币不足") >= 0, "提示「金币不足」")
	# 给 40 金币：先买治疗药水（12），再买锋利剑刃（18），体魄（15）差 10 买不起
	injected += 40 - main.coins
	main.coins = 40
	main.hud.set_coins(40)
	p.hp = 20.0
	await create_timer(0.8).timeout
	p.position = Vector3(heal_item.position.x, 0.0, heal_item.position.z + 0.5)
	await _wait(5)
	_check(bool(heal_item.get_meta("sold")) and main.coins == 28 and main.coins_spent == 12, "买下治疗药水：-12 金币（40 → 28），记入商店花费 12")
	_check(absf(p.hp - (20.0 + float(Economy.shop_offer("heal")["amount"]))) < 0.01, "治疗药水回复 30 生命（20 → %.0f）" % p.hp)
	await create_timer(0.8).timeout
	var dmg0: float = p.damage
	p.position = Vector3(dmg_item.position.x, 0.0, dmg_item.position.z + 0.5)
	await _wait(5)
	_check(bool(dmg_item.get_meta("sold")) and main.coins == 10 and absf(p.damage - (dmg0 + float(Economy.shop_offer("damage")["amount"]))) < 0.01, "买下锋利剑刃：-18 金币（28 → 10），攻击力 +3")
	await create_timer(0.8).timeout
	p.position = Vector3(hp_item.position.x, 0.0, hp_item.position.z + 0.5)
	await _wait(5)
	_check(not bool(hp_item.get_meta("sold")) and main.coins == 10, "只剩 10 金币时买不起 15 金币的强健体魄")
	var hp_max0: float = p.max_hp
	injected += 15 - main.coins
	main.coins = 15
	main.hud.set_coins(15)
	# 人还站在强健体魄前：金币够了，等「金币不足」冷却（0.7 秒）过去就会自动买下
	await create_timer(0.95).timeout
	await _wait(2)
	_check(bool(hp_item.get_meta("sold")) and main.coins == 0 and main.coins_spent == 45, "凑够 15 金币后买下强健体魄：金币归零，累计商店花费 45")
	_check(absf(p.max_hp - (hp_max0 + 25.0)) < 0.01, "强健体魄最大生命 +25（%.0f → %.0f）" % [hp_max0, p.max_hp])
	_check(main.coins == _sum_sources(main) - main.coins_spent + injected, "账目守恒：本局金币 %d = 进账 %d - 花费 %d + 测试注入 %d" % [main.coins, _sum_sources(main), main.coins_spent, injected])

	# ================================================================ 3. 小BOSS / 大BOSS 掉币 + 大层首通奖励（只给一次）
	print("[3] BOSS 掉币与大层首通")
	# 第 1 小层小BOSS：掉 8 金币，之后才选海克斯，最内层先记金币
	main.floor_num = 1
	main._build_floor()
	await _wait(3)
	main._enter_room(main.dungeon.boss_cell, "N")
	await _wait(3)
	var c_b: int = main.coins
	var kb: int = int(main.coin_sources["kill"])
	for e in get_nodes_in_group("enemies"):
		e.take_damage(99999999.0)
	await process_frame
	await _wait(3)
	_check(main.state == MState.REWARD, "击败小BOSS进入海克斯三选一")
	_check(main.coins == c_b + Economy.MINIBOSS_COINS and int(main.coin_sources["kill"]) == kb + Economy.MINIBOSS_COINS, "小BOSS 掉 8 金币并记入「击杀」")
	await create_timer(0.75).timeout
	_force_reward(main, "b_sharp")
	main._on_reward_chosen(0)
	await _wait(3)
	_check(main.floor_num == 2 and int(main.coin_sources["first_clear"]) == 0, "小层 BOSS 不算大层首通（未发首通奖励）")

	# 第 3 小层大BOSS：掉 15 金币 + 第 1 大层首通 30 金币
	main.floor_num = 3
	main._build_floor()
	await _wait(3)
	main._enter_room(main.dungeon.boss_cell, "N")
	await _wait(3)
	var c_big: int = main.coins
	for e in get_nodes_in_group("enemies"):
		e.take_damage(99999999.0)
	await process_frame
	await create_timer(0.75).timeout
	_check(main.coins == c_big + Economy.BIGBOSS_COINS, "大BOSS 掉 15 金币")
	_force_reward(main, "b_sharp")
	main._on_reward_chosen(0)
	await _wait(3)
	_check(main.floor_num == 4, "大层首通后进入第 4 层")
	_check(main.coins == c_big + Economy.BIGBOSS_COINS + Economy.first_clear_bonus(1) and int(main.coin_sources["first_clear"]) == Economy.first_clear_bonus(1), "首次击败第 1 大层大BOSS：首通奖励 +%d 金币并记入「首通」" % Economy.first_clear_bonus(1))
	_check(SaveData.cleared_layers == 1 and SaveData.hub_unlocked() == 2, "首通同时解锁局外第 2 层")
	# 再打一次第 1 大层的大BOSS（重新打第 3 层）：不再给首通奖励
	main.floor_num = 3
	main._build_floor()
	await _wait(3)
	main._enter_room(main.dungeon.boss_cell, "N")
	await _wait(3)
	var c_re: int = main.coins
	var fc_before: int = int(main.coin_sources["first_clear"])
	for e in get_nodes_in_group("enemies"):
		e.take_damage(99999999.0)
	await process_frame
	await create_timer(0.75).timeout
	_force_reward(main, "b_sharp")
	main._on_reward_chosen(0)
	await _wait(3)
	_check(main.coins == c_re + Economy.BIGBOSS_COINS and int(main.coin_sources["first_clear"]) == fc_before, "重复通关已首通的大层不再发首通奖励（只有大BOSS 的 15 金币）")
	_check(SaveData.cleared_layers == 1, "重复通关不会让已通关大层数虚增")

	# ================================================================ 4. 金币倍率（海克斯「财富猎手」coin_mult ×1.5）
	print("[4] 金币倍率")
	p.coin_mult = 1.5
	main.floor_num = 4
	main._build_floor()
	await _wait(3)
	var bcell4: Vector2i = _find_cell(main.dungeon, "battle")
	main._enter_room(bcell4, "N")
	await _wait(4)
	var n4: int = get_nodes_in_group("enemies").size()
	var c4: int = main.coins
	for e in get_nodes_in_group("enemies"):
		e.take_damage(999999.0)
	await _wait(4)
	var k4: int = Economy.kill_coins(4)
	var r4: int = Economy.room_clear_bonus(4)
	var expect4: int = n4 * int(round(k4 * 1.5)) + int(round(r4 * 1.5))
	_check(main.coins == c4 + expect4, "coin_mult 1.5：第 2 大层清一个战斗房进账 %d（实际 %d）" % [expect4, main.coins - c4])
	p.coin_mult = 1.0

	# ================================================================ 5. 金币明细与结算入账（死亡）
	print("[5] 金币明细与结算入账")
	_check(main.coins == _sum_sources(main) - main.coins_spent + injected, "账目守恒（含倍率与首通）：金币 %d = 进账 %d - 花费 %d + 测试注入 %d" % [main.coins, _sum_sources(main), main.coins_spent, injected])
	_check(int(main.coin_sources["kill"]) > 0 and int(main.coin_sources["clear"]) > 0 and int(main.coin_sources["treasure"]) > 0 and int(main.coin_sources["first_clear"]) > 0, "明细五项里有击杀 / 清房 / 宝箱 / 首通")
	var gold0: int = SaveData.gold
	var total0: int = SaveData.total_gold
	var run1_coins: int = main.coins
	main._on_player_died()
	_check(main.state == MState.GAME_OVER, "死亡进入结算")
	_check(SaveData.gold == gold0 + main.coins and SaveData.total_gold == total0 + main.coins, "死亡结算：本局 %d 金币存入营地（营地金币 %d → %d）" % [main.coins, gold0, SaveData.gold])
	var stat: String = main.hud._over_stats.text
	_check(stat.find("金币明细：") >= 0, "结算面板显示「金币明细」")
	_check(stat.find("击杀 ") >= 0 and stat.find("清房 ") >= 0 and stat.find("宝箱 15") >= 0 and stat.find("首通 30") >= 0, "明细列出 击杀 / 清房 / 宝箱 15 / 首通 30")
	_check(stat.find("商店花费 45") >= 0, "明细列出 商店花费 45")
	_check(stat.find("结余 %d" % main.coins) >= 0, "明细列出 结余 %d" % main.coins)
	_check(stat.find("已存入营地（营地金币 %d）" % SaveData.gold) >= 0, "结算显示已存入营地（营地金币 %d）" % SaveData.gold)

	# ================================================================ 6. 通关奖励（第 15 层）
	print("[6] 通关奖励")
	main._show_weapon_select()
	main._on_weapon_chosen("sword")
	await _wait(3)
	p = main.player
	p._invuln = 999.0
	_check(main.coins == 0 and _sum_sources(main) == 0 and main.coins_spent == 0, "重新开局：明细与花费清零")
	main.floor_num = 15
	main._build_floor()
	await _wait(3)
	main._enter_room(main.dungeon.boss_cell, "N")
	await _wait(3)
	for e in get_nodes_in_group("enemies"):
		e.take_damage(999999999.0)
	await process_frame
	await create_timer(0.75).timeout
	_force_reward(main, "b_sharp")
	var gold_before_v: int = SaveData.gold
	var wins0: int = SaveData.wins
	main._on_reward_chosen(0)
	await process_frame
	var layer5_bonus: int = Economy.first_clear_bonus(5)
	_check(main.state == MState.GAME_OVER and main.hud._over_title.text.find("通关") >= 0, "选完海克斯后进入通关结算")
	_check(int(main.coin_sources["victory"]) == Economy.VICTORY_BONUS, "通关奖励 +%d 记入「通关奖励」" % Economy.VICTORY_BONUS)
	_check(main.coins == Economy.BIGBOSS_COINS + layer5_bonus + Economy.VICTORY_BONUS, "第 15 层结算金币 = 大BOSS 15 + 第 5 大层首通 %d + 通关奖励 %d = %d（实际 %d）" % [layer5_bonus, Economy.VICTORY_BONUS, Economy.BIGBOSS_COINS + layer5_bonus + Economy.VICTORY_BONUS, main.coins])
	_check(SaveData.gold == gold_before_v + main.coins and SaveData.wins == wins0 + 1, "通关结算：金币 %d 入账营地，通关次数 +1" % main.coins)
	var run2_coins: int = main.coins
	_check(SaveData.cleared_layers == 5 and SaveData.hub_unlocked() == 5, "通关后局外五层全部解锁")
	var vstat: String = main.hud._over_stats.text
	_check(vstat.find("通关奖励 %d" % Economy.VICTORY_BONUS) >= 0 and vstat.find("已存入营地（营地金币 %d）" % SaveData.gold) >= 0, "通关结算面板显示「通关奖励 150」与营地金币")

	# ================================================================ 7. 局外消费：金币从局内一路花到局外（守恒）
	print("[7] 局外消费与金币守恒")
	change_scene_to_file("res://scenes/hub.tscn")
	for i in 5:
		await process_frame
	var hub = current_scene
	_check(hub != null and hub.name == "Hub", "回到局外营地")
	var camp_gold: int = SaveData.gold
	_check(camp_gold == gold_before_v + Economy.BIGBOSS_COINS + layer5_bonus + Economy.VICTORY_BONUS and hub._hud._gold_label.text == "营地金币：%d" % camp_gold, "营地金币 = 之前结余 + 本局入账（%d），顶部显示一致" % camp_gold)
	# 把营地金币压到 10，验证「不够就买不了」
	_check(SaveData.spend_gold(camp_gold - 10) and SaveData.gold == 10, "（测试铺垫）把营地金币压到 10")
	hub._update_header()
	var net_change: int = -(camp_gold - 10)
	var bs := _find_interactable(hub, "npc", "id", "blacksmith")
	_interact_at(hub, bs)
	hub._on_dialog_option("upgrade")
	_check(SaveData.npc_level("blacksmith") == 0 and SaveData.gold == 10 and hub._hud._dialog_text.text.find("金币不足（还差 10 金币）") >= 0, "10 金币升不起 20 金的淬火：提示还差 10，金币不变")
	SaveData.add_gold(70)      # 10 + 70 = 80
	hub._update_header()
	hub._on_dialog_option("upgrade")
	_check(SaveData.npc_level("blacksmith") == 1 and SaveData.gold == 60 and hub._hud._gold_label.text == "营地金币：60", "升「淬火」Lv 1：-20 金币（80 → 60）")
	hub._on_dialog_option("close")
	var mer := _find_interactable(hub, "npc", "id", "merchant")
	_interact_at(hub, mer)
	var buy_text: String = "购买「双刀」（%d 金币）" % int(HubData.npc("merchant")["price"])
	_check(_btn_texts(hub._hud).has(buy_text), "商人出售双刀，标价与 hub_data 一致（%s）" % buy_text)
	hub._on_dialog_option("buy")
	_check(not SaveData.has_weapon("dual") and SaveData.gold == 60 and hub._hud._dialog_text.text.find("金币不足（还差 20 金币）") >= 0, "60 金币买不起 80 金的双刀：提示还差 20，金币不变")
	SaveData.add_gold(20)
	hub._update_header()
	hub._on_dialog_option("buy")
	_check(SaveData.has_weapon("dual") and Weapons.is_unlocked("dual") and SaveData.gold == 0 and hub._hud._gold_label.text == "营地金币：0", "凑够 80 金买下双刀：金币归零、武器解锁")
	hub._on_dialog_option("close")
	# 总账：起始 camp_gold → 压到 10 → +70 +20 → -20 -80 = 0
	_check(SaveData.gold == camp_gold + net_change + 70 + 20 - 20 - 80, "总账守恒：%d（原营地金币）%+d +70 +20 -20 -80 = %d" % [camp_gold, net_change, SaveData.gold])
	_check(SaveData.gold == 0, "花完后营地金币 = 0")
	_check(not SaveData.spend_gold(1) and SaveData.gold == 0, "金币为 0 时借不出钱（spend_gold(1) = false）")

	# ================================================================ 8. 存档往返
	print("[8] 存档往返")
	SaveData.reset_memory()
	SaveData.load_game()
	_check(SaveData.gold == 0 and SaveData.npc_level("blacksmith") == 1 and SaveData.has_weapon("dual") and SaveData.cleared_layers == 5, "重新读盘：金币 0 / 铁匠 Lv1 / 双刀已解锁 / 已通关 5 大层")
	_check(SaveData.runs == 2 and SaveData.wins == 1, "生涯统计保留：2 局、通关 1 次")
	_check(SaveData.total_gold == run1_coins + run2_coins and SaveData.total_gold == gold_before_v + run2_coins, "累计金币 = 两局入账之和（%d = %d + %d），且等于通关前营地金币 %d + 通关进账 %d" % [SaveData.total_gold, run1_coins, run2_coins, gold_before_v, run2_coins])
	_check(SaveData.hub_unlocked() == 5 and Weapons.is_unlocked("dual"), "读盘后局外五层解锁、双刀仍可选")

	SaveData.delete_save()
	print("")
	print("F 部分自检结果：%d 项通过，%d 项失败" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)