extends RefCounted
## 小层房间地图（以撒的结合式网格地图）：
## 用「随机游走」在网格上生成 5~8 间相连的房间，保证包含：
##   起点房(START) / BOSS 房(最远的尽头房) / 商店房(SHOP) / 宝箱房(TREASURE) / 若干战斗房(BATTLE)
## rooms 里每个房间存一个字典：{"cell": Vector2i, "type": String, "cleared": bool, "visited": bool}
## 方向命名：N = 上(-Z)，S = 下(+Z)，W = 左(-X)，E = 右(+X)

const DIRS := {"N": Vector2i(0, -1), "S": Vector2i(0, 1), "W": Vector2i(-1, 0), "E": Vector2i(1, 0)}
const DIR_ORDER := ["N", "S", "W", "E"]
const OPPOSITE := {"N": "S", "S": "N", "W": "E", "E": "W"}

const TYPE_START := "start"
const TYPE_BATTLE := "battle"
const TYPE_TREASURE := "treasure"
const TYPE_SHOP := "shop"
const TYPE_BOSS := "boss"

const MAX_COL := 3      # 网格列范围 ±3
const MAX_ROW := 2      # 网格行范围 ±2

var rooms: Dictionary = {}              # Vector2i -> 房间字典
var start_cell: Vector2i = Vector2i.ZERO
var boss_cell: Vector2i = Vector2i.ZERO


## 生成一张地图：room_count 为房间数量（5~8）
func generate(room_count: int, rng: RandomNumberGenerator) -> void:
	rooms.clear()
	room_count = clampi(room_count, 4, 12)

	# 1) 随机游走：每次从已有房间里挑一个，往随机方向长出新房间
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var guard := 0
	while cells.size() < room_count and guard < 500:
		guard += 1
		var base: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		var dname: String = DIR_ORDER[rng.randi_range(0, 3)]
		var nb: Vector2i = base + DIRS[dname]
		if absi(nb.x) > MAX_COL or absi(nb.y) > MAX_ROW:
			continue
		if cells.has(nb):
			continue
		cells.append(nb)

	for c in cells:
		rooms[c] = {"cell": c, "type": TYPE_BATTLE, "cleared": false, "visited": false}

	# 2) 起点房固定为 (0,0)
	start_cell = Vector2i.ZERO
	rooms[start_cell]["type"] = TYPE_START
	rooms[start_cell]["cleared"] = true

	# 3) BOSS 房 = 离起点最远的房间（同距离优先选邻居最少的，让 BOSS 房在尽头）
	var dist := _bfs(start_cell)
	var far: Vector2i = start_cell
	var far_d := -1
	var far_deg := 99
	for c in cells:
		if c == start_cell:
			continue
		var d: int = int(dist.get(c, 0))
		var deg: int = neighbors(c).size()
		if d > far_d or (d == far_d and deg < far_deg):
			far = c
			far_d = d
			far_deg = deg
	boss_cell = far
	rooms[boss_cell]["type"] = TYPE_BOSS

	# 4) 剩下的房间随机挑 1 间做商店、1 间做宝箱房（房间够就一定有）
	var rest: Array[Vector2i] = []
	for c in cells:
		if c != start_cell and c != boss_cell:
			rest.append(c)
	for i in range(rest.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Vector2i = rest[i]
		rest[i] = rest[j]
		rest[j] = tmp
	if rest.size() >= 1:
		rooms[rest[0]]["type"] = TYPE_SHOP
		rooms[rest[0]]["cleared"] = true
	if rest.size() >= 2:
		rooms[rest[1]]["type"] = TYPE_TREASURE
		rooms[rest[1]]["cleared"] = true


func _bfs(from: Vector2i) -> Dictionary:
	var dist: Dictionary = {from: 0}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for dname in DIR_ORDER:
			var nb: Vector2i = c + DIRS[dname]
			if rooms.has(nb) and not dist.has(nb):
				dist[nb] = int(dist[c]) + 1
				queue.append(nb)
	return dist


## 某个房间在四个方向上相邻的房间方向名列表
func neighbors(cell: Vector2i) -> Array[String]:
	var out: Array[String] = []
	for dname in DIR_ORDER:
		if rooms.has(cell + DIRS[dname]):
			out.append(dname)
	return out


func room_at(cell: Vector2i) -> Dictionary:
	return rooms.get(cell, {})


## 某个格子上是否与起点连通（生成的房间一定是连通的）
func is_reachable(cell: Vector2i) -> bool:
	return _bfs(start_cell).has(cell)


func type_name(t: String) -> String:
	match t:
		TYPE_START:
			return "起点"
		TYPE_BATTLE:
			return "战斗"
		TYPE_TREASURE:
			return "宝箱"
		TYPE_SHOP:
			return "商店"
		TYPE_BOSS:
			return "BOSS"
	return "?"