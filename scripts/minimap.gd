extends Control
## 右上角小地图（以撒的结合式）：
## - 已去过的房间：亮色方块（未清空偏暗红 / 已清空偏蓝）
## - 与已去过房间相邻、但还没进去的房间：灰色轮廓方块
## - 当前所在房间：金色粗边框
## - 房间标记：BOSS 房 "B"（红）、商店 "$"（金）、宝箱 "T"（青）、起点 "S"（灰白）
## 以当前房间为中心绘制，往哪个方向走地图就往反方向滚动。

const CELL := 20.0
const GAP := 10.0

var dungeon = null
var current_cell: Vector2i = Vector2i.ZERO
var font: Font = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(236, 168)
	size = custom_minimum_size


func setup(d, cell: Vector2i) -> void:
	dungeon = d
	current_cell = cell
	queue_redraw()


func _cell_pos(cell: Vector2i) -> Vector2:
	var center := size * 0.5
	return center + Vector2(cell.x - current_cell.x, cell.y - current_cell.y) * (CELL + GAP)


func _is_visible(cell: Vector2i) -> bool:
	var room: Dictionary = dungeon.rooms[cell]
	if room["visited"]:
		return true
	# 还没去过，但挨着某个去过的房间 → 显示为灰色轮廓
	for dname in dungeon.neighbors(cell):
		var nb: Dictionary = dungeon.rooms.get(cell + dungeon.DIRS[dname], {})
		if not nb.is_empty() and nb["visited"]:
			return true
	return false


func _draw() -> void:
	# 底板
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.07, 0.12, 0.84))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.32, 0.42, 0.62, 0.95), false, 2.0)
	if font != null:
		draw_string(font, Vector2(size.x - 44, size.y - 6), "小地图", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 0.55, 0.72))
	if dungeon == null:
		return

	# 1) 先画房间之间的通道连线
	for cell in dungeon.rooms.keys():
		if not _is_visible(cell):
			continue
		var a := _cell_pos(cell)
		for dname in dungeon.neighbors(cell):
			var nb_cell: Vector2i = cell + dungeon.DIRS[dname]
			if not _is_visible(nb_cell):
				continue
			# 只画一次（按方向顺序：N 与 W 画）
			if dname != "N" and dname != "W":
				continue
			var b := _cell_pos(nb_cell)
			draw_line(a, b, Color(0.36, 0.46, 0.64, 0.95), 4.0)

	# 2) 画房间方块
	for cell in dungeon.rooms.keys():
		if not _is_visible(cell):
			continue
		var room: Dictionary = dungeon.rooms[cell]
		var visited: bool = room["visited"]
		var cleared: bool = room["cleared"]
		var rect := Rect2(_cell_pos(cell) - Vector2(CELL, CELL) * 0.5, Vector2(CELL, CELL))
		var fill: Color
		var border: Color
		if not visited:
			fill = Color(0.13, 0.16, 0.23, 0.9)
			border = Color(0.32, 0.36, 0.46, 0.9)
		elif not cleared:
			fill = Color(0.42, 0.22, 0.2, 0.95)
			border = Color(0.75, 0.42, 0.36, 0.95)
		else:
			fill = Color(0.2, 0.34, 0.52, 0.95)
			border = Color(0.5, 0.68, 0.92, 0.95)
		draw_rect(rect, fill)
		# 类型标记
		var mark := ""
		var mark_col := Color(0.9, 0.92, 1.0)
		match room["type"]:
			"boss":
				mark = "B"
				mark_col = Color(1.0, 0.4, 0.36)
			"shop":
				mark = "$"
				mark_col = Color(1.0, 0.85, 0.35)
			"treasure":
				mark = "T"
				mark_col = Color(0.45, 0.95, 0.9)
			"start":
				mark = "S"
				mark_col = Color(0.75, 0.8, 0.9)
		if not visited:
			mark_col = Color(mark_col.r, mark_col.g, mark_col.b, 0.45)
		if mark != "" and font != null:
			draw_string(font, rect.position + Vector2(0, CELL - 5), mark, HORIZONTAL_ALIGNMENT_CENTER, CELL, 13, mark_col)
		# 边框：当前房间金色粗框，其余细框
		if cell == current_cell:
			draw_rect(rect.grow(1.0), Color(1.0, 0.85, 0.35), false, 3.0)
		else:
			draw_rect(rect, border, false, 1.5)