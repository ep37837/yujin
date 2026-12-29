extends RefCounted
## 存档与局外进度（E 部分）
##
## 存档文件默认 user://save.json（JSON 文本，可手动备份/删除）。
## 内容：
##   gold            营地金币（每局结束时把本局剩余金币存进来，在局外商店 / NPC 成长消费）
##   cleared_layers  已击败的大层大 BOSS 数（0~5）；局外已解锁层数 = min(1 + cleared_layers, 5)
##   weapons         已解锁武器 id 列表（与 weapons.gd 的 Weapons.unlocked 同步，祖传剑始终有）
##   npc_levels      { npc_id: 已购买等级 }（5 条局外成长线，见 hub_data.gd）
##   best_floor / runs / wins / total_kills / total_gold  生涯统计
##
## 用法：进场景时 SaveData.ensure_loaded()；改动后调 save_game() 或对应封装函数。
## 测试时把 SaveData.path 指到别的文件即可隔离开。

const Weapons := preload("res://scripts/weapons.gd")

static var path: String = "user://save.json"
static var loaded: bool = false

static var gold: int = 0
static var cleared_layers: int = 0
static var weapons: Array[String] = ["sword"]
static var npc_levels: Dictionary = {}
static var best_floor: int = 0
static var runs: int = 0
static var wins: int = 0
static var total_kills: int = 0
static var total_gold: int = 0


## 把内存里的进度恢复成「全新存档」的默认值（不写盘）
static func reset_memory() -> void:
	gold = 0
	cleared_layers = 0
	weapons = ["sword"]
	npc_levels = {}
	best_floor = 0
	runs = 0
	wins = 0
	total_kills = 0
	total_gold = 0


## 还没有读过盘就读一次（每个场景 _ready 里调用）
static func ensure_loaded() -> void:
	if loaded:
		return
	load_game()


## 从存档文件读取进度；文件不存在或损坏时按全新存档处理
static func load_game() -> void:
	reset_memory()
	loaded = true
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var txt: String = f.get_as_text()
			f.close()
			var data = JSON.parse_string(txt)
			if data is Dictionary:
				gold = maxi(int(data.get("gold", 0)), 0)
				cleared_layers = clampi(int(data.get("cleared_layers", 0)), 0, 5)
				best_floor = maxi(int(data.get("best_floor", 0)), 0)
				runs = maxi(int(data.get("runs", 0)), 0)
				wins = maxi(int(data.get("wins", 0)), 0)
				total_kills = maxi(int(data.get("total_kills", 0)), 0)
				total_gold = maxi(int(data.get("total_gold", 0)), 0)
				weapons = []
				var wl = data.get("weapons", ["sword"])
				if wl is Array:
					for w in wl:
						var wid: String = String(w)
						if Weapons.DATA.has(wid) and not weapons.has(wid):
							weapons.append(wid)
				var lv = data.get("npc_levels", {})
				if lv is Dictionary:
					for k in lv.keys():
						npc_levels[String(k)] = maxi(int(lv[k]), 0)
	_sync_weapons()


## 把存档里的武器列表同步到 Weapons.unlocked（祖传剑始终解锁）
static func _sync_weapons() -> void:
	if not weapons.has("sword"):
		weapons.append("sword")
	Weapons.unlocked = weapons.duplicate()


## 写盘
static func save_game() -> void:
	loaded = true
	var data := {
		"version": 1,
		"gold": gold,
		"cleared_layers": cleared_layers,
		"weapons": weapons,
		"npc_levels": npc_levels,
		"best_floor": best_floor,
		"runs": runs,
		"wins": wins,
		"total_kills": total_kills,
		"total_gold": total_gold,
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()


## 清空存档（主菜单「重置存档」用）
static func delete_save() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	reset_memory()
	loaded = true
	_sync_weapons()


static func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	save_game()


## 花金币：不够返回 false（不扣钱）
static func spend_gold(cost: int) -> bool:
	if cost < 0 or gold < cost:
		return false
	gold -= cost
	save_game()
	return true


static func has_weapon(id: String) -> bool:
	return weapons.has(id)


## 解锁武器并写盘
static func unlock_weapon(id: String) -> void:
	if id == "" or not Weapons.DATA.has(id):
		return
	if not weapons.has(id):
		weapons.append(id)
	Weapons.unlock(id)
	save_game()


static func npc_level(id: String) -> int:
	return int(npc_levels.get(id, 0))


static func set_npc_level(id: String, level: int) -> void:
	npc_levels[id] = maxi(level, 0)
	save_game()


## 局外已解锁（已打通）的层数：初始 1 层，每击败一个大层大 BOSS +1，最多 5 层
static func hub_unlocked() -> int:
	return clampi(1 + cleared_layers, 1, 5)


## 击败第 layer 大层的大 BOSS：记录进度并解锁下一局外层
## 返回值：是否是「首次」击败这个（或更深）大层 —— main.gd 用来发首通金币奖励（F 部分）
static func record_big_boss_clear(layer: int) -> bool:
	var l: int = clampi(layer, 1, 5)
	var first: bool = l > cleared_layers
	if first:
		cleared_layers = l
	save_game()
	return first


## 一局结束（死亡 / 通关 / 中途返回营地）：本局剩余金币存入营地，更新统计
static func finish_run(run_coins: int, floor_reached: int, run_kills: int, victory: bool) -> void:
	runs += 1
	if victory:
		wins += 1
	var c: int = maxi(run_coins, 0)
	gold += c
	total_gold += c
	total_kills += maxi(run_kills, 0)
	best_floor = maxi(best_floor, floor_reached)
	save_game()


## 把局外成长加成写进玩家属性（main.gd :: start_run 里 equip_weapon 之后调用）
## 数值与 hub_data.gd 里 NPC 的描述一一对应
static func apply_meta_bonuses(player) -> void:
	var lv_hp: int = npc_level("blacksmith")
	if lv_hp > 0:
		player.max_hp += 10.0 * lv_hp
		player.hp = player.max_hp
	var lv_atk: int = npc_level("ranger")
	if lv_atk > 0:
		player.damage *= 1.0 + 0.04 * lv_atk
	var lv_armor: int = npc_level("artisan")
	if lv_armor > 0:
		player.damage_taken_mult = maxf(1.0 - 0.03 * lv_armor, 0.5)
	var lv_mp: int = npc_level("witch")
	if lv_mp > 0:
		player.max_mp += 5.0 * lv_mp
		player.mp = player.max_mp
		player.mp_regen += 0.4 * lv_mp
	var lv_en: int = npc_level("keeper")
	if lv_en > 0:
		player.energy_gain_mult *= 1.0 + 0.06 * lv_en