extends RefCounted
## 金币经济配置表（F 部分）：所有和金币有关的数值都集中在这里，改平衡只改这一个文件
##
## 【金币从哪来（局内）】
##   击杀普通敌人   KILL_BASE + (大层 - 1)       第 1~5 大层：2 / 3 / 4 / 5 / 6
##   击杀小 BOSS    MINIBOSS_COINS = 8
##   击杀大 BOSS    BIGBOSS_COINS = 15
##   首次清空战斗房 ROOM_CLEAR_BASE + 大层        第 1~5 大层：3 / 4 / 5 / 6 / 7（BOSS 房不算，BOSS 本身掉币已给）
##   宝箱房结晶     TREASURE_COINS = 15
##   大层首通奖励   FIRST_CLEAR_DROP * 大层       30 / 60 / 90 / 120 / 150（同一个大层只给一次，见 SaveData.record_big_boss_clear 返回值）
##   通关奖励       VICTORY_BONUS = 150（打穿第 15 层，不乘倍率）
##
## 【金币花到哪去】
##   局内商店房：SHOP_OFFERS（三件商品，价格固定）
##   局外营地：NPC 成长与商店（hub_data.gd :: NPCS，如双刀 80 金）
##
## 【倍率与结算】
##   除通关奖励外，以上所有来源都乘玩家 coin_mult（海克斯「财富猎手」+50%）
##   每局结束（死亡 / 通关 / 暂停返回营地）把本局剩余金币全额存入营地（SaveData.finish_run）
##   局内商店花掉的金币不会再存进营地（已花掉），结算面板会列出「金币明细」

const WorldData := preload("res://scripts/world_data.gd")

const KILL_BASE := 2                 # 普通敌人击杀掉币基数（每往下一大层 +1）
const MINIBOSS_COINS := 8            # 小 BOSS 击杀掉币
const BIGBOSS_COINS := 15            # 大 BOSS 击杀掉币
const ROOM_CLEAR_BASE := 2           # 战斗房首次清空奖励基数（+ 大层）
const TREASURE_COINS := 15           # 宝箱房「余烬结晶」
const FIRST_CLEAR_DROP := 30         # 首次击败第 N 大层大 BOSS 的额外奖励 = 30 × N
const VICTORY_BONUS := 150           # 通关（第 15 层）额外奖励，不乘 coin_mult

## 局内商店房三件商品：amount 为效果数值（回血 / 攻击 / 最大生命）
const SHOP_OFFERS := [
	{"id": "heal", "name": "治疗药水", "desc": "回复 30 生命", "price": 12, "amount": 30.0},
	{"id": "damage", "name": "锋利剑刃", "desc": "攻击力 +3", "price": 18, "amount": 3.0},
	{"id": "max_hp", "name": "强健体魄", "desc": "最大生命 +25", "price": 15, "amount": 25.0},
]

## 结算面板「金币明细」的显示顺序：key 与 main.gd :: coin_sources 的键一致
const SOURCE_LABELS := [
	["kill", "击杀"],
	["clear", "清房"],
	["treasure", "宝箱"],
	["first_clear", "首通"],
	["victory", "通关奖励"],
]


## 击杀一个敌人掉多少金币（未乘 coin_mult）
static func kill_coins(floor_num: int, is_miniboss: bool = false, is_big_boss: bool = false) -> int:
	if is_big_boss:
		return BIGBOSS_COINS
	if is_miniboss:
		return MINIBOSS_COINS
	return KILL_BASE + (WorldData.layer_index(floor_num) - 1)


## 首次清空一间战斗房的奖励金币（未乘 coin_mult）
static func room_clear_bonus(floor_num: int) -> int:
	return ROOM_CLEAR_BASE + WorldData.layer_index(floor_num)


## 首次击败第 layer 大层大 BOSS 的额外奖励（未乘 coin_mult）
static func first_clear_bonus(layer: int) -> int:
	return FIRST_CLEAR_DROP * clampi(layer, 1, clampi(WorldData.THEMES.size(), 1, 99))


## 按 id 取商店商品（找不到返回空字典）
static func shop_offer(id: String) -> Dictionary:
	for o in SHOP_OFFERS:
		if String(o["id"]) == id:
			return o
	return {}