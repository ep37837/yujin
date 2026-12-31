extends SceneTree
## E 部分自检（存档 / 主菜单与暂停 / 局外五层与 NPC 传送 / NPC 互动成长 / 局外商店与武器获取）
## 用法（项目根目录下）：
##   godot --headless --path . -s res://tools/meta_test.gd
## 全程使用独立临时存档 user://meta_test_save.json，绝不触碰玩家真实存档 user://save.json

const SAVE_TMP := "user://meta_test_save.json"

var _passed := 0
var _failed := 0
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


func _goto(path: String) -> Node:
	change_scene_to_file(path)
	for i in 4:
		await process_frame
	return current_scene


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


## 把角色瞬移到交互点并尝试交互
func _interact_at(hub, it: Dictionary) -> void:
	hub._avatar.position = Vector3(it["pos"].x, 0.0, it["pos"].z)
	hub._update_focus()
	hub._try_interact()


func _run() -> void:
	SaveData = load("res://scripts/save_data.gd")
	HubData = load("res://scripts/hub_data.gd")
	Weapons = load("res://scripts/weapons.gd")
	SaveData.path = SAVE_TMP
	SaveData.delete_save()

	# ================================================================ 1. 存档内核
	print("[1] 存档内核 SaveData")
	_check(SaveData.gold == 0 and SaveData.cleared_layers == 0 and SaveData.weapons == ["sword"], "全新存档：0 金币、0 通关大层、只有祖传剑")
	_check(SaveData.hub_unlocked() == 1 and not SaveData.has_weapon("dual"), "全新存档：局外只解锁第 1 层，双刀未拥有")
	SaveData.add_gold(100)
	_check(SaveData.gold == 100, "add_gold(100) → 营地金币 100")
	_check(not SaveData.spend_gold(150) and SaveData.gold == 100, "金币不足时 spend_gold 返回 false 且不扣钱")
	_check(SaveData.spend_gold(40) and SaveData.gold == 60, "spend_gold(40) → 扣 40，剩 60")
	SaveData.unlock_weapon("dual")
	_check(SaveData.has_weapon("dual") and Weapons.is_unlocked("dual"), "unlock_weapon(dual) → 存档与 Weapons.unlocked 同步解锁双刀")
	_check(FileAccess.file_exists(SAVE_TMP), "每次改动都会写入存档文件")
	SaveData.record_big_boss_clear(1)
	_check(SaveData.cleared_layers == 1 and SaveData.hub_unlocked() == 2, "击败第 1 大层大 BOSS → 局外解锁到第 2 层")
	SaveData.record_big_boss_clear(1)
	_check(SaveData.cleared_layers == 1, "重复记录同一大层不会重复累加")
	SaveData.record_big_boss_clear(5)
	_check(SaveData.hub_unlocked() == 5, "击败第 5 大层 → 局外五层全部解锁（上限 5）")
	_check(HubData.MAX_LAYER == 5 and HubData.NPCS.size() == 6, "局外配置表：5 层、6 个 NPC")
	_check(HubData.pedestal_weapon(2) == "bow" and HubData.pedestal_weapon(3) == "hammer" and HubData.pedestal_weapon(4) == "staff" and HubData.pedestal_weapon(1) == "" and HubData.pedestal_weapon(5) == "", "武器祭坛：2 层长弓 / 3 层重锤 / 4 层法杖，1、5 层没有")
	_check(HubData.next_cost(HubData.npc("blacksmith"), 5) == -1, "NPC 满级后 next_cost 返回 -1")
	SaveData.delete_save()
	_check(SaveData.gold == 0 and not Weapons.is_unlocked("dual"), "delete_save 清空存档并重置武器解锁")

	# ================================================================ 2. 主菜单
	print("[2] 主菜单 title.tscn")
	var title = await _goto("res://scenes/title.tscn")
	_check(title != null and title.name == "Title", "title.tscn 可正常加载")
	_check(title._stats_label.text.find("营地金币 0") >= 0 and title._stats_label.text.find("已打通大层 0 / 5") >= 0, "主菜单显示生涯统计：金币 0、已打通 0 / 5")
	_check(title._reset_btn.text == "重置存档", "重置存档按钮默认文案")
	title._on_reset()
	_check(title._confirm_reset and title._reset_btn.text.find("确认清空") >= 0, "重置存档需二次确认（第一次点击只改提示文案）")
	title._on_reset()
	_check(not title._confirm_reset and title._reset_btn.text == "重置存档", "第二次点击才真正重置并恢复按钮文案")
	var space_event := InputEventKey.new()
	space_event.keycode = KEY_SPACE
	space_event.pressed = true
	title._unhandled_input(space_event)
	for i in 4:
		await process_frame
	_check(current_scene != null and current_scene.name == "Hub", "主菜单按空格可进入营地（与界面提示一致）")

	# ================================================================ 3. 局外第 1 层：NPC 成长 / 商店
	print("[3] 局外营地第 1 层（王国）")
	var hub = await _goto("res://scenes/hub.tscn")
	_check(hub != null and hub.name == "Hub", "hub.tscn 可正常加载")
	_check(hub.current_layer == 1 and hub._hud._title_label.text.find("王国") >= 0 and hub._hud._title_label.text.find("第 1 / 5 层") >= 0, "进入局外第 1 层「王国」（1 / 5）")
	_check(hub._hud._unlocked_label.text == "已打通：1 / 5 层", "顶部显示已打通 1 / 5 层")
	_check(hub._interactables.size() == 4, "第 1 层交互点 4 个：远征之门、传送石碑、铁匠、商人")
	_check(hub._weapons_text() == "祖传宝剑", "已拥有武器只有祖传宝剑")

	# 铁匠：金币不足 → 提示；加钱 → 升级成功并写盘
	var bs := _find_interactable(hub, "npc", "id", "blacksmith")
	_check(not bs.is_empty(), "第 1 层有铁匠·霍恩")
	_interact_at(hub, bs)
	_check(hub._hud.is_dialog_open() and hub._hud._dialog_title.text == "铁匠 · 霍恩", "靠近铁匠按 E 弹出对话")
	var bs_btns: Array = _btn_texts(hub._hud)
	_check(bs_btns.has("升级「淬火」（20 金币）"), "对话框列出升级选项「淬火」（20 金币）")
	hub._on_dialog_option("upgrade")
	_check(SaveData.npc_level("blacksmith") == 0 and hub._hud._dialog_text.text.find("金币不足（还差 20 金币）") >= 0, "金币不足：升级失败并提示还差 20 金币")
	SaveData.add_gold(100)
	hub._update_header()
	hub._on_dialog_option("upgrade")
	_check(SaveData.npc_level("blacksmith") == 1 and SaveData.gold == 80, "升到 Lv 1：扣 20 金币，剩 80")
	_check(hub._hud._dialog_text.text.find("Lv 1 / 5") >= 0 and _btn_texts(hub._hud).has("升级「淬火」（35 金币）"), "升级后对话刷新：Lv 1 / 5，下一档 35 金币")
	_check(hub._hud._gold_label.text == "营地金币：80", "顶部金币同步为 80")
	hub._on_dialog_option("close")
	_check(not hub._hud.is_dialog_open(), "「离开」关闭对话")

	# 商人：80 金币买双刀
	var mer := _find_interactable(hub, "npc", "id", "merchant")
	_interact_at(hub, mer)
	_check(hub._hud._dialog_title.text == "商人 · 巴扎" and _btn_texts(hub._hud).has("购买「双刀」（80 金币）"), "商人出售双刀（80 金币）")
	hub._on_dialog_option("buy")
	_check(SaveData.has_weapon("dual") and Weapons.is_unlocked("dual") and SaveData.gold == 0, "花 80 金币买下双刀：已拥有、金币归零")
	_check(hub._hud._dialog_text.text.find("成交") >= 0 and not _btn_texts(hub._hud).has("购买「双刀」（80 金币）"), "买下后对话更新且不再出现购买按钮")
	_check(hub._hud._weapons_label.text == "已拥有武器：祖传宝剑 / 双刀", "顶部武器列表加入双刀")
	hub._on_dialog_option("close")

	# 读回存档：铁匠 Lv 1、双刀已拥有
	SaveData.reset_memory()
	SaveData.load_game()
	_check(SaveData.npc_level("blacksmith") == 1 and SaveData.has_weapon("dual") and Weapons.is_unlocked("dual"), "重新读盘：铁匠等级与双刀解锁状态都保留")
	hub._update_header()

	# ================================================================ 4. 传送石碑 / 局外五层 / 武器祭坛
	print("[4] 传送石碑与各层")
	_interact_at(hub, _find_interactable(hub, "stone"))
	_check(hub._hud._dialog_title.text == "传送石碑", "使用传送石碑弹出传送面板")
	var st_btns: Array = _btn_texts(hub._hud)
	_check(st_btns.size() == 2 and st_btns[0].find("第 1 层「王国」（当前所在）") >= 0 and st_btns[1] == "离开", "只打通 1 层时：列表只有第 1 层（当前所在）与离开")
	hub._on_dialog_option("tp:2")
	_check(hub.current_layer == 1, "未打通的层无法传送（tp:2 无效）")
	hub._close_dialog()
	SaveData.record_big_boss_clear(1)
	hub._update_header()
	_check(hub._hud._unlocked_label.text == "已打通：2 / 5 层", "打通第 1 大层后顶部变为已打通 2 / 5 层")
	_interact_at(hub, _find_interactable(hub, "stone"))
	st_btns = _btn_texts(hub._hud)
	_check(st_btns.size() == 3 and st_btns[1].find("第 2 层「精灵之森」") >= 0, "打通后传送面板出现第 2 层「精灵之森」")
	hub._on_dialog_option("tp:2")
	_check(hub.current_layer == 2 and hub._hud._title_label.text.find("精灵之森") >= 0 and hub._hud._title_label.text.find("第 2 / 5 层") >= 0, "传送到局外第 2 层「精灵之森」")
	_check(not hub._hud.is_dialog_open(), "传送后自动关闭对话")
	var ranger := _find_interactable(hub, "npc", "id", "ranger")
	_check(not ranger.is_empty(), "第 2 层有游侠·艾琳")
	var ped := _find_interactable(hub, "pedestal")
	_check(not ped.is_empty() and String(ped["data"]["weapon"]) == "bow", "第 2 层有武器祭坛（长弓）")
	_interact_at(hub, ped)
	_check(hub._hud._dialog_title.text == "武器祭坛" and _btn_texts(hub._hud).has("领取「精灵长弓」"), "武器祭坛对话框出现「领取「精灵长弓」」")
	hub._on_dialog_option("claim")
	_check(SaveData.has_weapon("bow") and Weapons.is_unlocked("bow"), "领取长弓成功")
	_check(hub._hud._weapons_label.text.find("长弓") >= 0, "顶部武器列表加入长弓")
	hub._on_dialog_option("close")
	# 回到第 1 层再传回来（互相传送）
	_interact_at(hub, _find_interactable(hub, "stone"))
	hub._on_dialog_option("tp:1")
	_check(hub.current_layer == 1 and hub._hud._title_label.text.find("王国") >= 0, "从第 2 层传送回第 1 层「王国」")
	_interact_at(hub, _find_interactable(hub, "stone"))
	hub._on_dialog_option("tp:2")
	_check(hub.current_layer == 2, "已打通的层之间可以来回传送")
	# 未解锁层不可进入
	hub._set_layer(3)
	_check(hub.current_layer == 2, "未解锁的第 3 层进不去（被夹回第 2 层）")
	# 第 3 层：矮人国 / 工匠 / 重锤祭坛
	SaveData.record_big_boss_clear(2)
	hub._update_header()
	hub._set_layer(3)
	_check(hub.current_layer == 3 and hub._hud._title_label.text.find("矮人国") >= 0 and hub._hud._title_label.text.find("第 3 / 5 层") >= 0, "打通第 2 大层后进入局外第 3 层「矮人国」")
	_check(not _find_interactable(hub, "npc", "id", "artisan").is_empty(), "第 3 层有工匠·杜林")
	var ped3 := _find_interactable(hub, "pedestal")
	_check(not ped3.is_empty() and String(ped3["data"]["weapon"]) == "hammer", "第 3 层武器祭坛是重锤")
	_interact_at(hub, ped3)
	hub._on_dialog_option("claim")
	_check(SaveData.has_weapon("hammer"), "领取重锤成功")
	hub._on_dialog_option("close")
	# 第 4 层：女巫谷 / 女巫 / 法杖祭坛
	SaveData.record_big_boss_clear(3)
	hub._update_header()
	hub._set_layer(4)
	_check(hub.current_layer == 4 and hub._hud._title_label.text.find("女巫谷") >= 0 and not _find_interactable(hub, "npc", "id", "witch").is_empty(), "第 4 层「女巫谷」有女巫·莫甘娜")
	var ped4 := _find_interactable(hub, "pedestal")
	_check(not ped4.is_empty() and String(ped4["data"]["weapon"]) == "staff", "第 4 层武器祭坛是法杖")
	_interact_at(hub, ped4)
	hub._on_dialog_option("claim")
	_check(SaveData.has_weapon("staff"), "领取法杖成功")
	hub._on_dialog_option("close")
	hub._set_layer(5)
	_check(hub.current_layer == 4, "只打通 3 个大层时第 5 层进不去（被夹回第 4 层）")
	var total_npc := 0
	for l in range(1, 6):
		total_npc += HubData.npcs_in_layer(l).size()
	_check(total_npc == 6, "五层 NPC 合计 6 个，每层都有")

	# ================================================================ 5. 远征之门 → 局内：局外加成 / 大 BOSS 记录 / 死亡结算
	print("[5] 远征之门 → 局内")
	hub._set_layer(1)
	var por := _find_interactable(hub, "portal")
	_interact_at(hub, por)
	_check(hub._hud._dialog_title.text == "远征之门" and _btn_texts(hub._hud).has("出发！（进入地牢）"), "远征之门对话框出现「出发！」")
	hub._on_dialog_option("go")
	for i in 5:
		await process_frame
	var main = current_scene
	_check(main != null and main.name == "Main", "点「出发！」进入局内 main.tscn")
	var MState = main.State
	_check(main.state == MState.WEAPON_SELECT, "进入局内先到武器选择")
	var sel: Array = Weapons.list_for_select()
	var unlocked_n := 0
	for w in sel:
		if bool(w.get("unlocked", false)):
			unlocked_n += 1
	_check(unlocked_n == 5, "局外商店+祭坛拿到的双刀/长弓/重锤/法杖在五选一里全部可选（共 5 把）")
	main._on_weapon_chosen("dual")
	for i in 3:
		await process_frame
	_check(main.state == MState.PLAYING, "选择双刀后进入 PLAYING")
	var p = main.player
	_check(p != null and absf(p.max_hp - 110.0) < 0.01, "局外成长生效：铁匠 Lv 1 → 开局最大生命 110（100 + 10）")
	_check(p.hp == p.max_hp, "开局生命为满血")

	# 大 BOSS 层（第 4 大层第 3 小层 = 第 12 小层）选完海克斯 → 解锁局外第 5 层
	main.floor_num = 12
	main._build_floor()
	main.state = MState.REWARD
	main._reward_hexes.clear()
	main._reward_hexes.append({"id": "b_sharp"})
	main._reward_refreshed.clear()
	main._reward_refreshed.append(false)
	main._on_reward_chosen(0)
	_check(main.floor_num == 13 and main.state == MState.PLAYING, "大 BOSS 层选完海克斯进入第 13 小层")
	_check(SaveData.cleared_layers == 4 and SaveData.hub_unlocked() == 5, "击败第 4 大层大 BOSS → 存档记录已通关 4 个大层，局外五层全解锁")

	# 死亡：本局金币存入营地（只存一次）
	var gold0: int = SaveData.gold
	var runs0: int = SaveData.runs
	main.coins = 37
	main._on_player_died()
	_check(main.state == MState.GAME_OVER and main.hud._over_title.text == "你倒下了", "玩家死亡进入结算「你倒下了」")
	_check(SaveData.gold == gold0 + 37 and SaveData.runs == runs0 + 1, "死亡结算：本局 37 金币存入营地，runs +1")
	_check(SaveData.best_floor >= 12, "生涯统计记录最远层数 ≥ 12")
	_check(main.hud._over_stats.text.find("已存入营地（营地金币 %d）" % (gold0 + 37)) >= 0, "结算面板显示「已存入营地（营地金币 N）」")
	main.coins = 999
	main._on_player_died()
	_check(SaveData.gold == gold0 + 37, "同一局不会重复结算金币")

	# ================================================================ 6. 暂停菜单 / 中途返回营地
	print("[6] 暂停与返回营地")
	main._show_weapon_select()
	main._on_weapon_chosen("sword")
	for i in 3:
		await process_frame
	_check(main.state == MState.PLAYING, "重新开一局（祖传剑）进入 PLAYING")
	main.coins = 12
	main._toggle_pause()
	_check(paused and main.hud._pause_layer.visible, "暂停：场景树暂停 + 暂停面板显示")
	_check(main.hud.process_mode == Node.PROCESS_MODE_ALWAYS, "HUD 在暂停时仍能响应（PROCESS_MODE_ALWAYS）")
	main._resume_from_pause()
	_check(not paused and not main.hud._pause_layer.visible, "继续游戏：取消暂停并收起面板")
	main._toggle_pause()
	_check(paused and main.hud._pause_layer.visible, "再次暂停成功")
	main._pause_back_to_hub()
	for i in 6:
		await process_frame
	hub = current_scene
	_check(hub != null and hub.name == "Hub", "暂停面板「返回营地」→ 回到局外 hub.tscn")
	_check(not paused, "返回营地后场景树不再暂停")
	_check(SaveData.gold == gold0 + 37 + 12 and SaveData.runs == runs0 + 2, "中途返回营地：本局 12 金币也存入营地")
	_check(hub._hud._gold_label.text == "营地金币：%d" % SaveData.gold, "营地顶部金币同步刷新")
	_check(hub.current_layer == 1 and hub._hud._unlocked_label.text == "已打通：5 / 5 层", "回到第 1 层营地，已打通 5 / 5 层")
	# 第 5 层：魔王城 / 守火人 / 无祭坛 / 传送面板列出 1~5 层
	hub._set_layer(5)
	_check(hub.current_layer == 5 and hub._hud._title_label.text.find("魔王城") >= 0 and hub._hud._title_label.text.find("第 5 / 5 层") >= 0, "五层全通后可进入第 5 层「魔王城」")
	_check(not _find_interactable(hub, "npc", "id", "keeper").is_empty(), "第 5 层有守火人·灰烬")
	_check(_find_interactable(hub, "pedestal").is_empty(), "第 5 层没有武器祭坛")
	_interact_at(hub, _find_interactable(hub, "stone"))
	st_btns = _btn_texts(hub._hud)
	_check(st_btns.size() == 6 and st_btns[4].find("第 5 层「魔王城」（当前所在）") >= 0, "五层全通：传送面板列出 1~5 层（当前层置灰）")
	hub._on_dialog_option("tp:1")
	_check(hub.current_layer == 1, "从第 5 层传送回第 1 层")

	# ================================================================ 7. 局外成长加成逐项生效（直接对玩家对象验证）
	print("[7] 局外加成逐项")
	SaveData.set_npc_level("blacksmith", 2)
	SaveData.set_npc_level("ranger", 3)
	SaveData.set_npc_level("artisan", 2)
	SaveData.set_npc_level("witch", 2)
	SaveData.set_npc_level("keeper", 2)
	var PlayerScene = load("res://scenes/player.tscn")
	var ptest = PlayerScene.instantiate()
	ptest.equip_weapon("sword")
	var base_hp: float = ptest.max_hp
	var base_dmg: float = ptest.damage
	var base_mp: float = ptest.max_mp
	var base_regen: float = ptest.mp_regen
	var base_en: float = ptest.energy_gain_mult
	SaveData.apply_meta_bonuses(ptest)
	_check(absf(ptest.max_hp - (base_hp + 20.0)) < 0.01 and ptest.hp == ptest.max_hp, "铁匠 Lv 2：最大生命 +20 并回满")
	_check(absf(ptest.damage - base_dmg * 1.12) < 0.01, "游侠 Lv 3：所有伤害 +12%")
	_check(absf(ptest.damage_taken_mult - 0.94) < 0.001, "工匠 Lv 2：受到伤害 ×0.94")
	_check(absf(ptest.max_mp - (base_mp + 10.0)) < 0.01 and absf(ptest.mp_regen - (base_regen + 0.8)) < 0.01, "女巫 Lv 2：蓝条上限 +10、回复 +0.8/秒")
	_check(absf(ptest.energy_gain_mult - base_en * 1.12) < 0.01, "守火人 Lv 2：能量获取 +12%")
	ptest.free()

	# ================================================================ 8. 通关结算（finish_run 直测）+ 存档往返
	print("[8] 通关 / 存档往返")
	var g1: int = SaveData.gold
	var w1: int = SaveData.wins
	SaveData.finish_run(55, 15, 321, true)
	_check(SaveData.gold == g1 + 55 and SaveData.wins == w1 + 1 and SaveData.best_floor == 15, "通关结算：金币 +55、wins +1、最远层 15")
	var snap_gold: int = SaveData.gold
	var snap_runs: int = SaveData.runs
	var snap_wins: int = SaveData.wins
	var snap_cleared: int = SaveData.cleared_layers
	var snap_lv: int = SaveData.npc_level("keeper")
	SaveData.reset_memory()
	SaveData.load_game()
	_check(SaveData.gold == snap_gold and SaveData.runs == snap_runs and SaveData.wins == snap_wins and SaveData.cleared_layers == snap_cleared and SaveData.npc_level("keeper") == snap_lv, "reset_memory 后从存档文件读回：金币/局数/通关/层数/NPC 等级全部一致")
	_check(SaveData.weapons.has("dual") and SaveData.weapons.has("bow") and SaveData.weapons.has("hammer") and SaveData.weapons.has("staff") and SaveData.weapons.has("sword"), "存档读回后 5 把武器全部解锁")

	# ================================================================ 9. 主菜单统计同步 + 重置存档
	print("[9] 主菜单统计与重置")
	title = await _goto("res://scenes/title.tscn")
	_check(title._stats_label.text.find("营地金币 %d" % snap_gold) >= 0 and title._stats_label.text.find("已打通大层 %d / 5" % snap_cleared) >= 0 and title._stats_label.text.find("已通关 %d 次" % snap_wins) >= 0, "主菜单统计与存档一致")
	title._on_reset()
	title._on_reset()
	_check(SaveData.gold == 0 and SaveData.cleared_layers == 0 and SaveData.weapons == ["sword"] and not Weapons.is_unlocked("dual"), "主菜单重置存档：金币/层数/武器全部归零")
	_check(title._stats_label.text.find("营地金币 0") >= 0 and title._stats_label.text.find("武器：祖传宝剑") >= 0, "重置后主菜单统计刷新")
	_check(not FileAccess.file_exists(SAVE_TMP), "重置后临时存档文件已删除")

	print("")
	print("E 部分自检结果：%d 项通过，%d 项失败" % [_passed, _failed])
	SaveData.delete_save()
	quit(0 if _failed == 0 else 1)