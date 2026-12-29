extends RefCounted
## 世界配置表：5 个大层（主题）→ 每个大层 3 个小层 → 每个小层一张 5~8 间房的地图
## 全局层号 floor_num 从 1 到 15：第 1~3 层 = 王国，4~6 = 精灵之森，7~9 = 矮人国，10~12 = 女巫谷，13~15 = 魔王城
##
## 每个主题包含：
## - name / desc：大层名称与简介（名称与顺序只是暂定，后续加新大层往 THEMES 里追加即可）
## - tint：主题色调（地面与敌人染色用）
## - pool：普通战斗房的敌人种类池（整数对应 enemy.gd 的 Kind：0 史莱姆 1 蝙蝠 2 法师 3 蛮兽）
## - miniboss：每个小层末尾 BOSS 房的小 BOSS（elite：血量/体型更大）
## - boss：每个大层最后（第 3 小层）BOSS 房的大 BOSS
## - weapon：通关本大层后按设定获得 / 可留意到的武器（用于后续局外武器获取提示）

const THEMES_TOTAL := 5             # 大层总数
const SUBFLOORS_PER_LAYER := 3      # 每个大层里的小层数量
const ROOMS_MIN := 5                # 每个小层最少的房间数
const ROOMS_MAX := 8                # 每个小层最多的房间数
const TOTAL_FLOORS := THEMES_TOTAL * SUBFLOORS_PER_LAYER   # = 15，通关层数

const THEMES := [
	{
		"id": "kingdom",
		"name": "王国",
		"desc": "王都废墟，史莱姆与蝙蝠盘踞",
		"tint": Color(0.62, 0.74, 1.0),
		"pool": [0, 0, 1, 3],
		"miniboss": {"kind": 0, "name": "史莱姆王", "tint": Color(0.55, 1.0, 0.72)},
		"boss": {"kind": 4, "name": "王国 · 堕落骑士", "tint": Color(0.82, 0.85, 1.0)},
		"weapon": "sword",
	},
	{
		"id": "elf",
		"name": "精灵之森",
		"desc": "古木参天，蝙蝠与祭司在林中游荡",
		"tint": Color(0.52, 0.95, 0.62),
		"pool": [1, 1, 2, 0],
		"miniboss": {"kind": 2, "name": "森林祭司", "tint": Color(0.55, 1.0, 0.6)},
		"boss": {"kind": 4, "name": "腐化古树妖", "tint": Color(0.55, 0.95, 0.6)},
		"weapon": "bow",
	},
	{
		"id": "dwarf",
		"name": "矮人国",
		"desc": "熔炉与矿坑深处，重甲蛮兽成群",
		"tint": Color(1.0, 0.78, 0.5),
		"pool": [3, 3, 0, 1],
		"miniboss": {"kind": 3, "name": "矮人守卫长", "tint": Color(1.0, 0.75, 0.42)},
		"boss": {"kind": 4, "name": "熔炉巨像", "tint": Color(1.0, 0.68, 0.38)},
		"weapon": "hammer",
	},
	{
		"id": "witch",
		"name": "女巫谷",
		"desc": "雾气弥漫的魔法沼泽，女巫与奥术生物出没",
		"tint": Color(0.74, 0.58, 0.98),
		"pool": [2, 2, 1, 0],
		"miniboss": {"kind": 2, "name": "女巫学徒", "tint": Color(0.82, 0.55, 1.0)},
		"boss": {"kind": 4, "name": "女巫女王", "tint": Color(0.8, 0.5, 1.0)},
		"weapon": "staff",
	},
	{
		"id": "demon",
		"name": "魔王城",
		"desc": "魔王盘踞的漆黑宫殿，一切强敌的源头",
		"tint": Color(0.95, 0.5, 0.5),
		"pool": [3, 2, 1, 1],
		"miniboss": {"kind": 3, "name": "魔王近卫", "tint": Color(1.0, 0.45, 0.45)},
		"boss": {"kind": 4, "name": "魔王 · 烬灭之主", "tint": Color(1.0, 0.4, 0.4)},
		"weapon": "",
	},
]


## 全局层号对应的大层主题（字典）
static func theme_of(floor_num: int) -> Dictionary:
	var idx: int = clampi(int((floor_num - 1) / SUBFLOORS_PER_LAYER), 0, THEMES.size() - 1)
	return THEMES[idx]


## 第几大层（1 起）
static func layer_index(floor_num: int) -> int:
	return int((floor_num - 1) / SUBFLOORS_PER_LAYER) + 1


## 大层里的第几个小层（1 起）
static func subfloor_of(floor_num: int) -> int:
	return (floor_num - 1) % SUBFLOORS_PER_LAYER + 1


## 这一层是不是大层最后一小层（BOSS 房里是大 BOSS）
static func is_big_boss_floor(floor_num: int) -> bool:
	return subfloor_of(floor_num) == SUBFLOORS_PER_LAYER


## 这一层的小地图房间数（5~8，由传入的随机数生成器决定）
static func rooms_for(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(ROOMS_MIN, ROOMS_MAX)


## 一局的总层数（所有大层的小层加起来；以后往 THEMES 加新大层会自动变多）
static func total_floors() -> int:
	return THEMES.size() * SUBFLOORS_PER_LAYER