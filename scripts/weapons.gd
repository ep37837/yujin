extends RefCounted
## 武器数据表：5 把武器的基础属性、普攻 / 特攻 / 大招的数值。
## 开局五选一：未解锁的武器显示为锁定（解锁由局外商店/对应层数负责，见 Weapons.unlocked）。
##
## 单位说明：伤害为基础值；攻速 = 每秒普攻次数；移速 = 米/秒。

const ORDER: Array[String] = ["sword", "dual", "bow", "hammer", "staff"]

## 已解锁的武器（后续由存档 / 局外系统读写）
static var unlocked: Array[String] = ["sword"]

const DATA := {
	"sword": {
		"id": "sword",
		"name": "祖传宝剑",
		"tag": "近战 · 均衡",
		"desc": "家族世代传下的长剑，挥砍迅捷稳健，可斩出远程剑气。",
		"damage": 12.0,
		"attack_speed": 1.6,
		"move_speed": 5.75,
		"normal": {"range": 1.0, "combo": [1.0, 1.0, 1.4]},
		"special": {"name": "剑气斩", "mp": 20.0, "damage": 22.0, "desc": "挥出一道穿透敌人的远程剑气"},
		"ult": {"name": "剑阵", "damage": 46.0, "desc": "以自身为中心展开大范围剑阵斩击"},
	},
	"dual": {
		"id": "dual",
		"name": "双刀",
		"tag": "近战 · 高攻速",
		"desc": "轻巧锋利的双刀，攻速极快但单次伤害偏低，可突进连斩。",
		"damage": 6.0,
		"attack_speed": 2.8,
		"move_speed": 6.1,
		"normal": {"range": 0.9, "combo": [1.0]},
		"special": {"name": "突进斩", "mp": 18.0, "damage": 16.0, "desc": "向前突进一段距离并斩击沿途敌人"},
		"ult": {"name": "旋风连斩", "damage": 42.0, "desc": "原地高速旋转，连续三次范围斩击"},
	},
	"bow": {
		"id": "bow",
		"name": "精灵长弓",
		"tag": "远程 · 射击",
		"desc": "精灵匠人打造的长弓，远距离射击，可蓄力射出穿透箭。",
		"damage": 10.0,
		"attack_speed": 1.4,
		"move_speed": 5.75,
		"normal": {"range": 0.0, "combo": [1.0]},
		"special": {"name": "蓄力穿透箭", "mp": 18.0, "damage": 26.0, "desc": "射出一支可穿透多个敌人的强化箭"},
		"ult": {"name": "箭雨", "damage": 44.0, "desc": "在瞄准位置降下大范围箭雨"},
	},
	"hammer": {
		"id": "hammer",
		"name": "矮人重锤",
		"tag": "近战 · 高伤害",
		"desc": "矮人打造的沉重战锤，出手慢、后摇大，但伤害与击退很高。",
		"damage": 26.0,
		"attack_speed": 0.75,
		"move_speed": 5.2,
		"normal": {"range": 1.55, "combo": [1.0]},
		"special": {"name": "砸地冲击", "mp": 25.0, "damage": 30.0, "desc": "向前砸地，震击前方范围的敌人"},
		"ult": {"name": "大地震击", "damage": 55.0, "desc": "重砸地面，震击周围大范围敌人"},
	},
	"staff": {
		"id": "staff",
		"name": "女巫法杖",
		"tag": "远程 · 魔法",
		"desc": "女巫的魔法法杖，发射魔法弹，可放出追踪弹与魔法爆发。",
		"damage": 9.0,
		"attack_speed": 1.5,
		"move_speed": 5.75,
		"normal": {"range": 0.0, "combo": [1.0]},
		"special": {"name": "追踪弹", "mp": 20.0, "damage": 12.0, "desc": "发射三枚会追踪敌人的魔法弹"},
		"ult": {"name": "魔法爆发", "damage": 42.0, "desc": "以自身为中心引发大范围魔法爆发"},
	},
}


static func get_data(id: String) -> Dictionary:
	return DATA.get(id, DATA["sword"])


static func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


static func unlock(id: String) -> void:
	if DATA.has(id) and not unlocked.has(id):
		unlocked.append(id)


## 给「开局五选一」面板用的列表
static func list_for_select() -> Array:
	var out: Array = []
	for i in ORDER.size():
		var d: Dictionary = DATA[ORDER[i]]
		out.append({
			"id": d["id"],
			"index": i + 1,
			"name": d["name"],
			"tag": d["tag"],
			"desc": d["desc"],
			"special_name": d["special"]["name"],
			"special_mp": d["special"]["mp"],
			"ult_name": d["ult"]["name"],
			"unlocked": is_unlocked(d["id"]),
		})
	return out