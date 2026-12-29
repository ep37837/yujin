extends RefCounted
## 局外配置表（E 部分）：局外 5 层（与局内 5 个大层一一对应）+ NPC 成长线 + 商店 + 武器祭坛
##
## 设计：
##   - 局外层数 = 局内大层数 = 5（王国 / 精灵之森 / 矮人国 / 女巫谷 / 魔王城），名称与色调直接复用 world_data.gd
##   - 初始只打通第 1 层「王国」；每击败一个大层的大 BOSS，就打通对应的下一层
##   - 已打通的层之间可以用「传送石碑」互相传送
##   - 每层 NPC：
##       第 1 层 王国：铁匠·霍恩（成长：最大生命）、商人·巴扎（商店：双刀 80 金币）
##       第 2 层 精灵之森：游侠·艾琳（成长：伤害）+ 武器祭坛（精灵长弓）
##       第 3 层 矮人国：工匠·杜林（成长：减伤）+ 武器祭坛（矮人重锤）
##       第 4 层 女巫谷：女巫·莫甘娜（成长：蓝条）+ 武器祭坛（女巫法杖）
##       第 5 层 魔王城：守火人·灰烬（成长：能量获取）；按设定暂不放武器
##   - 所有层都有「远征之门」（进入地牢）与「传送石碑」

const WorldData := preload("res://scripts/world_data.gd")
const Weapons := preload("res://scripts/weapons.gd")

const MAX_LAYER := 5

# 交互点坐标（XZ 平面，与局内同一个 28×15 竞技场）
const PORTAL_POS := Vector3(0.0, 0.0, -5.2)     # 远征之门（进入地牢）
const STONE_POS := Vector3(0.0, 0.0, 4.6)       # 传送石碑（在已打通的局外层之间传送）
const PEDESTAL_POS := Vector3(5.5, 0.0, 1.2)    # 武器祭坛（第 2~4 层）
const AVATAR_START := Vector3(0.0, 0.0, 0.6)     # 进入局外时角色的站位

## NPC 表（一名 NPC 占一层）
## kind = "upgrade"：成长线（title / desc / max_level / costs）
## kind = "shop"   ：用金币购买武器（weapon / price）
const NPCS: Array = [
	{
		"id": "blacksmith", "layer": 1, "name": "铁匠 · 霍恩", "kind": "upgrade",
		"sprite": "brute", "sprite_h": 2.2, "tint": Color(0.95, 0.62, 0.42),
		"pos": Vector3(-6.5, 0.0, 2.0),
		"greet": "想在这地牢里多活几层？交点金币，我帮你把身板淬一淬。",
		"title": "淬火", "desc": "最大生命 +10 / 级", "max_level": 5,
		"costs": [20, 35, 50, 65, 80],
	},
	{
		"id": "merchant", "layer": 1, "name": "商人 · 巴扎", "kind": "shop",
		"sprite": "slime", "sprite_h": 1.5, "tint": Color(1.0, 0.85, 0.4),
		"pos": Vector3(6.5, 0.0, 2.0),
		"greet": "哟，新面孔！双刀可是好东西，攻速快得能绣花——80 金币，不二价。",
		"weapon": "dual", "price": 80,
	},
	{
		"id": "ranger", "layer": 2, "name": "游侠 · 艾琳", "kind": "upgrade",
		"sprite": "player", "sprite_h": 2.3, "tint": Color(0.62, 1.0, 0.66),
		"pos": Vector3(-5.5, 0.0, 1.2),
		"greet": "森林不会亏待有准备的人。跟我学几手，你的每一击都会更狠。",
		"title": "箭术心得", "desc": "所有伤害 +4% / 级", "max_level": 5,
		"costs": [30, 45, 60, 75, 90],
	},
	{
		"id": "artisan", "layer": 3, "name": "工匠 · 杜林", "kind": "upgrade",
		"sprite": "brute", "sprite_h": 2.1, "tint": Color(0.78, 0.84, 1.0),
		"pos": Vector3(-5.5, 0.0, 1.2),
		"greet": "矮人的手艺，一锤一锤敲出来的。穿上它，敌人的攻击就像挠痒痒。",
		"title": "精钢护甲", "desc": "受到的伤害 -3% / 级", "max_level": 5,
		"costs": [30, 45, 60, 75, 90],
	},
	{
		"id": "witch", "layer": 4, "name": "女巫 · 莫甘娜", "kind": "upgrade",
		"sprite": "mage", "sprite_h": 2.1, "tint": Color(0.85, 0.6, 1.0),
		"pos": Vector3(-5.5, 0.0, 1.2),
		"greet": "魔法的奥秘只渡有缘人……哦，还有肯付金币的人。",
		"title": "灵泉祝福", "desc": "蓝条上限 +5、蓝条回复 +0.4/秒 / 级", "max_level": 5,
		"costs": [25, 40, 55, 70, 85],
	},
	{
		"id": "keeper", "layer": 5, "name": "守火人 · 灰烬", "kind": "upgrade",
		"sprite": "boss", "sprite_h": 2.0, "tint": Color(1.0, 0.55, 0.35),
		"pos": Vector3(-5.5, 0.0, 1.2),
		"greet": "火还没灭。余烬与你共鸣，你的每一击都能点燃更多力量。",
		"title": "余烬共鸣", "desc": "能量获取 +6% / 级", "max_level": 5,
		"costs": [40, 60, 80, 100, 120],
	},
]


## 局外第 layer 层的主题（复用局内大层的名称 / 色调 / 简介）
static func layer_theme(layer: int) -> Dictionary:
	var idx: int = clampi(layer - 1, 0, WorldData.THEMES.size() - 1)
	return WorldData.THEMES[idx]


static func layer_name(layer: int) -> String:
	return String(layer_theme(layer)["name"])


static func npc(id: String) -> Dictionary:
	for d in NPCS:
		if d["id"] == id:
			return d
	return {}


static func npcs_in_layer(layer: int) -> Array:
	var out: Array = []
	for d in NPCS:
		if int(d["layer"]) == layer:
			out.append(d)
	return out


## 本层武器祭坛对应的武器 id（第 2~4 层有，其余层为 ""）
static func pedestal_weapon(layer: int) -> String:
	match layer:
		2:
			return "bow"
		3:
			return "hammer"
		4:
			return "staff"
		_:
			return ""


static func weapon_name(id: String) -> String:
	if id == "" or not Weapons.DATA.has(id):
		return ""
	return String(Weapons.get_data(id)["name"])


## 成长线当前等级的下一次价格；已满级返回 -1
static func next_cost(npc_def: Dictionary, level: int) -> int:
	var costs: Array = npc_def.get("costs", [])
	if level < 0 or level >= int(npc_def.get("max_level", costs.size())):
		return -1
	if level >= costs.size():
		return -1
	return int(costs[level])