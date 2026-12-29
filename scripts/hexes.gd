extends RefCounted
## 海克斯（Hex）数据表：BOSS 房通关后的三选一奖励（D 部分）
##
## 三个等级（稀有度和强度递增）：
##   0 = 蓝阶 · 稀有（常见，小幅直接提升）
##   1 = 紫阶 · 史诗（中等，开始改变打法）
##   2 = 金阶 · 传说（稀有，强力到能改变一局走向）
##
## 规则：
##   - 每层通关（击败 BOSS）后抽 3 个互不重复的海克斯供三选一
##   - 每格可以免费刷新 1 次：刷新后不会低于原档位（可能升档），且不会和原来 / 同组另两个重复
##   - 越往后的层，紫 / 金档概率越高（见 weights_for）
##
## 数值字段与 player.gd 里的属性一一对应，生效逻辑见 apply()

const TIER_BLUE := 0
const TIER_PURPLE := 1
const TIER_GOLD := 2

const TIER_NAMES: Array[String] = ["蓝阶 · 稀有", "紫阶 · 史诗", "金阶 · 传说"]

const POOL: Array = [
	# ---------------- 蓝阶 · 稀有 ----------------
	{"id": "b_sharp", "tier": 0, "name": "锐锋", "desc": "攻击力 +15%"},
	{"id": "b_swift", "tier": 0, "name": "迅捷", "desc": "攻击速度 +12%"},
	{"id": "b_vital", "tier": 0, "name": "强体", "desc": "最大生命 +20，并回复 20 点生命"},
	{"id": "b_shadow", "tier": 0, "name": "疾影", "desc": "闪避冷却 -20%"},
	{"id": "b_spring", "tier": 0, "name": "灵泉", "desc": "蓝条上限 +15，蓝条回复 +1.5/秒"},
	{"id": "b_blood", "tier": 0, "name": "嗜血", "desc": "吸血 +6%"},
	{"id": "b_reach", "tier": 0, "name": "长刃", "desc": "攻击范围 +15%"},
	# ---------------- 紫阶 · 史诗 ----------------
	{"id": "p_slash", "tier": 1, "name": "剑气专精", "desc": "特攻伤害 +30%，特攻蓝耗 -20%"},
	{"id": "p_heart", "tier": 1, "name": "剑心", "desc": "攻击力 +10%，攻击速度 +20%"},
	{"id": "p_guard", "tier": 1, "name": "铁壁", "desc": "防反伤害倍率 +0.5，防反持续时间 +0.6 秒"},
	{"id": "p_energy", "tier": 1, "name": "聚能", "desc": "攻击命中积攒的能量 +35%"},
	{"id": "p_fount", "tier": 1, "name": "生命源泉", "desc": "最大生命 +35，并每秒回复 1 点生命"},
	{"id": "p_wealth", "tier": 1, "name": "财富猎手", "desc": "金币获取 +50%，每次击杀回复 4 点生命"},
	{"id": "p_rage", "tier": 1, "name": "狂战之血", "desc": "生命越低伤害越高（最多 +40%）"},
	# ---------------- 金阶 · 传说 ----------------
	{"id": "g_ember", "tier": 2, "name": "余烬之怒", "desc": "大招伤害 +80%"},
	{"id": "g_master", "tier": 2, "name": "剑圣真意", "desc": "所有伤害 +25%"},
	{"id": "g_phoenix", "tier": 2, "name": "不死鸟之羽", "desc": "受到致命伤害时以 50% 生命复活一次"},
	{"id": "g_temper", "tier": 2, "name": "千锤百炼", "desc": "攻击力 +30%，攻击速度 +25%"},
	{"id": "g_vampire", "tier": 2, "name": "血族君主", "desc": "吸血 +25%，最大生命 +30"},
	{"id": "g_aegis", "tier": 2, "name": "不动如山", "desc": "防反伤害倍率 ×1.5，防反时间 +0.8 秒，格挡成功额外回复 15 能量"},
	{"id": "g_arcane", "tier": 2, "name": "魔力涌泉", "desc": "特攻蓝耗 -40%，蓝条回复 +3/秒，并立刻回满蓝条"},
]


static func all() -> Array:
	return POOL


static func find(id: String) -> Dictionary:
	for h in POOL:
		if h["id"] == id:
			return h
	return {}


static func tier_name(tier: int) -> String:
	return TIER_NAMES[clampi(tier, 0, 2)]


## 档位主色：蓝 / 紫 / 金
static func tier_color(tier: int) -> Color:
	match tier:
		0:
			return Color(0.35, 0.66, 1.0)
		1:
			return Color(0.72, 0.45, 1.0)
		_:
			return Color(1.0, 0.8, 0.32)


static func tier_short(tier: int) -> String:
	match tier:
		0:
			return "蓝"
		1:
			return "紫"
		_:
			return "金"


## 第 floor_num 层的三档抽取权重（百分比，和为 100）：越往后紫 / 金概率越高
static func weights_for(floor_num: int) -> Array[float]:
	var layer: int = clampi(int((floor_num - 1) / 3) + 1, 1, 5)
	var blue: float = maxf(62.0 - float(layer - 1) * 9.0, 22.0)
	var gold: float = minf(6.0 + float(layer - 1) * 4.5, 28.0)
	var purple: float = maxf(100.0 - blue - gold, 10.0)
	return [blue, purple, gold]


## 按权重抽一个档位，且不低于 min_tier
static func _roll_tier(floor_num: int, min_tier: int, rng: RandomNumberGenerator) -> int:
	var w: Array[float] = weights_for(floor_num)
	for t in min_tier:
		w[t] = 0.0
	var total := 0.0
	for x in w:
		total += x
	if total <= 0.0:
		return clampi(min_tier, 0, 2)
	var r: float = rng.randf() * total
	var acc := 0.0
	for t in 3:
		acc += w[t]
		if r < acc:
			return t
	return 2


## 从指定档位里抽一个没用过的海克斯；该档全被用过时返回 {}
static func _pick_from_tier(tier: int, used: Array, rng: RandomNumberGenerator) -> Dictionary:
	var cand: Array = []
	for h in POOL:
		if int(h["tier"]) == tier and not used.has(String(h["id"])):
			cand.append(h)
	if cand.is_empty():
		return {}
	var pick: Dictionary = cand[rng.randi_range(0, cand.size() - 1)]
	return pick.duplicate()


## 抽 count 个互不重复的海克斯（每个都带 id / name / desc / tier）
static func roll(floor_num: int, count: int = 3, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var r: RandomNumberGenerator = rng
	if r == null:
		r = RandomNumberGenerator.new()
		r.randomize()
	var out: Array[Dictionary] = []
	var used: Array[String] = []
	for i in count:
		# 按权重先抽档位；该档被抽空就顺延到别的档位
		var first: int = _roll_tier(floor_num, TIER_BLUE, r)
		var pick: Dictionary = {}
		for step in 3:
			var t: int = (first + step) % 3
			pick = _pick_from_tier(t, used, r)
			if not pick.is_empty():
				break
		if pick.is_empty():
			break
		out.append(pick)
		used.append(String(pick["id"]))
	return out


## 刷新某一格：新海克斯不会等于原项、也不会与同组其它项重复；
## 档位在「原档位 ~ 金阶」范围内按权重重抽（即不会降档，可能升档）
static func refresh(floor_num: int, current: Dictionary, exclude_ids: Array, rng: RandomNumberGenerator = null) -> Dictionary:
	var r: RandomNumberGenerator = rng
	if r == null:
		r = RandomNumberGenerator.new()
		r.randomize()
	var min_tier: int = int(current.get("tier", 0))
	var used: Array = exclude_ids.duplicate()
	used.append(String(current.get("id", "")))
	var first: int = _roll_tier(floor_num, min_tier, r)
	for step in 3:
		var t: int = (first + step) % 3
		if t < min_tier:
			continue
		var pick: Dictionary = _pick_from_tier(t, used, r)
		if not pick.is_empty():
			return pick
	# 兜底：实在抽不到就原样返回（正常不会走到这里）
	return current


## 把海克斯效果作用到玩家身上
static func apply(player, id: String) -> void:
	match id:
		# ---------------- 蓝阶 ----------------
		"b_sharp":
			player.damage *= 1.15
		"b_swift":
			player.attack_speed *= 1.12
		"b_vital":
			player.max_hp += 20.0
			player.heal(20.0)
		"b_shadow":
			player.dash_cooldown_max = maxf(player.dash_cooldown_max * 0.8, 0.2)
		"b_spring":
			player.max_mp += 15.0
			player.mp = minf(player.mp + 15.0, player.max_mp)
			player.mp_regen += 1.5
			player.mp_changed.emit(player.mp, player.max_mp)
		"b_blood":
			player.lifesteal += 0.06
		"b_reach":
			player.attack_range_scale += 0.15
		# ---------------- 紫阶 ----------------
		"p_slash":
			player.special_mult *= 1.3
			player.special_cost_mult *= 0.8
		"p_heart":
			player.damage *= 1.1
			player.attack_speed *= 1.2
		"p_guard":
			player.counter_mult += 0.5
			player.counter_time_max += 0.6
		"p_energy":
			player.energy_gain_mult *= 1.35
		"p_fount":
			player.max_hp += 35.0
			player.heal(35.0)
			player.hp_regen += 1.0
		"p_wealth":
			player.coin_mult += 0.5
			player.kill_heal += 4.0
		"p_rage":
			player.berserk += 0.4
		# ---------------- 金阶 ----------------
		"g_ember":
			player.ult_mult *= 1.8
		"g_master":
			player.attack_mult *= 1.25
		"g_phoenix":
			player.revive_charges += 1
		"g_temper":
			player.damage *= 1.3
			player.attack_speed *= 1.25
		"g_vampire":
			player.lifesteal += 0.25
			player.max_hp += 30.0
			player.heal(30.0)
		"g_aegis":
			player.counter_mult *= 1.5
			player.counter_time_max += 0.8
			player.guard_energy += 15.0
		"g_arcane":
			player.special_cost_mult *= 0.6
			player.mp_regen += 3.0
			player.mp = player.max_mp
			player.mp_changed.emit(player.mp, player.max_mp)
