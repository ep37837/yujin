extends RefCounted
## 存档与局外进度（E 部分）
##
## 存档文件默认 user://save.json（JSON 文本，可手动备份/删除）。
## 内容：
##   gold            营地金币
##   cleared_layers  已击败的大层大 BOSS 数（0~5）
##   weapons         已解锁武器 id 列表
##   npc_levels      { npc_id: 已购买等级 }
##   best_floor / runs / wins / total_kills / total_gold  生涯统计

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


static func ensure_loaded() -> void:
	if loaded:
		return
	load_game()


## 解析并应用一个存档文件。失败时不修改当前内存数据。
static func _read_save_file(file_path: String) -> bool:
	if not FileAccess.file_exists(file_path):
		return false
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		push_warning("无法打开存档文件：%s（错误码 %d）" % [file_path, FileAccess.get_open_error()])
		return false
	var txt := f.get_as_text()
	var read_error := f.get_error()
	f.close()
	if read_error != OK:
		push_warning("读取存档失败：%s（错误码 %d）" % [file_path, read_error])
		return false
	var data = JSON.parse_string(txt)
	if not data is Dictionary:
		push_warning("存档格式无效：%s" % file_path)
		return false

	# 先在局部变量中校验，再一次性应用，避免半份存档污染内存状态。
	var new_gold := maxi(int(data.get("gold", 0)), 0)
	var new_cleared := clampi(int(data.get("cleared_layers", 0)), 0, 5)
	var new_best := maxi(int(data.get("best_floor", 0)), 0)
	var new_runs := maxi(int(data.get("runs", 0)), 0)
	var new_wins := maxi(int(data.get("wins", 0)), 0)
	var new_kills := maxi(int(data.get("total_kills", 0)), 0)
	var new_total_gold := maxi(int(data.get("total_gold", 0)), 0)
	var new_weapons: Array[String] = []
	var wl = data.get("weapons", ["sword"])
	if wl is Array:
		for w in wl:
			var wid := String(w)
			if Weapons.DATA.has(wid) and not new_weapons.has(wid):
				new_weapons.append(wid)
	if not new_weapons.has("sword"):
		new_weapons.append("sword")
	var new_npc_levels: Dictionary = {}
	var lv = data.get("npc_levels", {})
	if lv is Dictionary:
		for k in lv.keys():
			new_npc_levels[String(k)] = maxi(int(lv[k]), 0)

	gold = new_gold
	cleared_layers = new_cleared
	best_floor = new_best
	runs = new_runs
	wins = new_wins
	total_kills = new_kills
	total_gold = new_total_gold
	weapons = new_weapons
	npc_levels = new_npc_levels
	return true


## 正式存档无效时尝试 .bak；恢复成功后不自动覆盖损坏原文件。
static func load_game() -> void:
	reset_memory()
	var backup_path := path + ".bak"
	var primary_ok := _read_save_file(path)
	if not primary_ok:
		var backup_ok := _read_save_file(backup_path)
		if backup_ok:
			push_warning("主存档无效，已从备份恢复：%s" % backup_path)
		elif FileAccess.file_exists(path) or FileAccess.file_exists(backup_path):
			push_error("主存档和备份均无法读取。原文件已保留，请勿覆盖，以便人工恢复。")
	loaded = true
	_sync_weapons()


static func _sync_weapons() -> void:
	if not weapons.has("sword"):
		weapons.append("sword")
	Weapons.unlocked = weapons.duplicate()


## 原子式保存：先写 .tmp 并检查写入，再把旧档移至 .bak，最后替换正式档。
## 任一步失败都尽量保留旧存档，并通过错误日志报告失败。
static func save_game() -> bool:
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
	var json_text := JSON.stringify(data, "\t")
	var temp_path := path + ".tmp"
	var backup_path := path + ".bak"
	var absolute_path := ProjectSettings.globalize_path(path)
	var absolute_temp := ProjectSettings.globalize_path(temp_path)
	var absolute_backup := ProjectSettings.globalize_path(backup_path)
	var parent_dir := absolute_path.get_base_dir()
	var dir_err := DirAccess.make_dir_recursive_absolute(parent_dir)
	if dir_err != OK:
		push_error("无法创建存档目录：%s（错误码 %d）" % [parent_dir, dir_err])
		return false

	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f == null:
		push_error("无法创建临时存档：%s（错误码 %d）" % [temp_path, FileAccess.get_open_error()])
		return false
	f.store_string(json_text)
	f.flush()
	var write_error := f.get_error()
	f.close()
	if write_error != OK:
		push_error("临时存档写入失败：%s（错误码 %d）" % [temp_path, write_error])
		DirAccess.remove_absolute(absolute_temp)
		return false

	# 旧备份可以删除；正式档先改名为备份，避免直接截断唯一有效存档。
	if FileAccess.file_exists(backup_path):
		var remove_backup_err := DirAccess.remove_absolute(absolute_backup)
		if remove_backup_err != OK:
			push_error("无法清理旧存档备份：%s（错误码 %d）" % [backup_path, remove_backup_err])
			DirAccess.remove_absolute(absolute_temp)
			return false

	var had_primary := FileAccess.file_exists(path)
	if had_primary:
		var backup_err := DirAccess.rename_absolute(absolute_path, absolute_backup)
		if backup_err != OK:
			push_error("无法将旧存档移入备份：%s（错误码 %d）" % [path, backup_err])
			DirAccess.remove_absolute(absolute_temp)
			return false

	var commit_err := DirAccess.rename_absolute(absolute_temp, absolute_path)
	if commit_err != OK:
		push_error("无法提交新存档：%s（错误码 %d）" % [path, commit_err])
		if had_primary and FileAccess.file_exists(backup_path):
			var restore_err := DirAccess.rename_absolute(absolute_backup, absolute_path)
			if restore_err != OK:
				push_error("严重：新存档提交失败，且旧存档恢复失败。备份仍保留在：%s" % backup_path)
		DirAccess.remove_absolute(absolute_temp)
		return false

	loaded = true
	return true


static func delete_save() -> bool:
	# 主档、备份和中断写入留下的临时文件都必须清理；失败时不谎报重置成功。
	for file_path in [path, path + ".bak", path + ".tmp"]:
		if not FileAccess.file_exists(file_path):
			continue
		var err := DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))
		if err != OK:
			push_error("删除存档文件失败：%s（错误码 %d）" % [file_path, err])
			return false
	reset_memory()
	loaded = true
	_sync_weapons()
	return true


static func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	gold += amount
	save_game()


static func spend_gold(cost: int) -> bool:
	if cost < 0 or gold < cost:
		return false
	gold -= cost
	save_game()
	return true


static func has_weapon(id: String) -> bool:
	return weapons.has(id)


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


static func hub_unlocked() -> int:
	return clampi(1 + cleared_layers, 1, 5)


static func record_big_boss_clear(layer: int) -> bool:
	var l: int = clampi(layer, 1, 5)
	var first: bool = l > cleared_layers
	if first:
		cleared_layers = l
	save_game()
	return first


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
