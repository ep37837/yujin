extends RefCounted
## 强化（遗物）定义：清空一层后从池子里随机抽 3 个供玩家选择

const POOL: Array = [
	{"id": "damage", "name": "锋利剑刃", "desc": "攻击力 +4"},
	{"id": "attack_speed", "name": "迅捷出手", "desc": "攻击速度 +25%"},
	{"id": "max_hp", "name": "强健体魄", "desc": "最大生命 +25，并恢复 25 点生命"},
	{"id": "move_speed", "name": "轻盈战靴", "desc": "移动速度 +0.5 米/秒"},
	{"id": "range", "name": "长刃", "desc": "攻击范围 +18%"},
	{"id": "lifesteal", "name": "吸血獠牙", "desc": "造成伤害的 15% 转化为生命"},
	{"id": "dash_cd", "name": "疾风步", "desc": "闪避冷却 -0.15 秒"},
	{"id": "heal", "name": "治愈药水", "desc": "立刻恢复 50% 最大生命"},
]


## 随机抽取 count 个不重复的强化 id
static func roll(count: int) -> Array[String]:
	var ids: Array[String] = []
	var indices: Array[int] = []
	for i in POOL.size():
		indices.append(i)
	indices.shuffle()
	for i in mini(count, indices.size()):
		ids.append(String(POOL[indices[i]]["id"]))
	return ids


## 把 id 列表翻译成可展示的 {name, desc} 字典
static func describe(ids: Array[String]) -> Array:
	var out: Array = []
	for id in ids:
		for item in POOL:
			if item["id"] == id:
				out.append(item)
				break
	return out


## 把强化效果作用到玩家身上
static func apply(player, id: String) -> void:
	match id:
		"damage":
			player.damage += 4.0
		"attack_speed":
			player.attack_speed *= 1.25
		"max_hp":
			player.max_hp += 25.0
			player.heal(25.0)
		"move_speed":
			player.move_speed += 0.5
		"range":
			player.attack_range_scale += 0.18
		"lifesteal":
			player.lifesteal += 0.15
		"dash_cd":
			player.dash_cooldown_max = maxf(player.dash_cooldown_max - 0.15, 0.3)
		"heal":
			player.heal(player.max_hp * 0.5)