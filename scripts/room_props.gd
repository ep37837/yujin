extends Node3D
## 局内真 3D 房间布景（RoomDiorama）
## 用 KayKit Dungeon Remastered（CC0）的模块化地牢件，按「大层主题 + 房型」拼出完整 3D 房间：
##   地板（大块地砖 + 中央 2m 小砖拼花 / 木地板）、北墙 + 东西墙（带真实门洞）、柱廊、壁挂火把、
##   火盆、旗帜、宝箱高台、带顶棚的商店摊位、BOSS 巨门 + 阶梯等。
## 所有构件走 ModelStyle 统一手绘墨线 + 两阶赛璐璐 shader；火把带真实 OmniLight + 加色光晕。
## 对外仍保留旧 RoomProps 的接口：apply / clear_props / obstacle_points / main_building / feature。

const KK_DIR := "res://assets/models/kk/dungeon/"
const GLOW_TEX := preload("res://assets/sprites/soft_glow.png")
const Fx := preload("res://scripts/fx.gd")
const INK_DARK := Color(0.028, 0.032, 0.052)

# 墙体统一加高一点，让北墙填满画面上沿，房间更气派
const WALL_Y := 1.14
const WALL_NZ := -9.55          # 北墙中心线
const WALL_SIDE_X := 18.40      # 东西墙中心线

# 5 大层配色（场景件 tint / 灯光 / 地面 / 外景暗部）
const THEME_STYLE := {
	"kingdom": {"stone": Color(0.76, 0.80, 0.96), "floor": Color(0.62, 0.66, 0.84), "wood": Color(0.92, 0.80, 0.68),
		"accent": Color(0.80, 0.20, 0.16), "gold": Color(1.0, 0.82, 0.42), "light": Color(1.0, 0.64, 0.34),
		"outer": Color(0.07, 0.08, 0.13), "banner": "banner_shield_red", "banner2": "banner_red"},
	"elf": {"stone": Color(0.64, 0.86, 0.70), "floor": Color(0.55, 0.78, 0.58), "wood": Color(0.82, 0.78, 0.56),
		"accent": Color(0.24, 0.55, 0.34), "gold": Color(0.78, 1.0, 0.55), "light": Color(0.62, 1.0, 0.60),
		"outer": Color(0.04, 0.09, 0.07), "banner": "banner_blue", "banner2": "banner_yellow"},
	"dwarf": {"stone": Color(0.96, 0.80, 0.64), "floor": Color(0.84, 0.66, 0.50), "wood": Color(1.0, 0.78, 0.54),
		"accent": Color(0.85, 0.42, 0.14), "gold": Color(1.0, 0.72, 0.32), "light": Color(1.0, 0.56, 0.26),
		"outer": Color(0.10, 0.07, 0.05), "banner": "banner_yellow", "banner2": "banner_red"},
	"witch": {"stone": Color(0.72, 0.62, 0.95), "floor": Color(0.58, 0.50, 0.82), "wood": Color(0.62, 0.52, 0.74),
		"accent": Color(0.42, 0.22, 0.62), "gold": Color(0.86, 0.62, 1.0), "light": Color(0.72, 0.5, 1.0),
		"outer": Color(0.07, 0.05, 0.12), "banner": "banner_blue", "banner2": "banner_blue"},
	"demon": {"stone": Color(0.68, 0.52, 0.56), "floor": Color(0.52, 0.42, 0.48), "wood": Color(0.52, 0.36, 0.34),
		"accent": Color(0.55, 0.10, 0.10), "gold": Color(1.0, 0.45, 0.30), "light": Color(1.0, 0.36, 0.22),
		"outer": Color(0.08, 0.03, 0.04), "banner": "banner_red", "banner2": "banner_red"},
}

# 房型氛围微调（乘在场景件 tint 上）
const ROOM_TINT := {
	"start": Color(1.0, 1.0, 1.0),
	"battle": Color(1.0, 1.0, 1.0),
	"treasure": Color(1.08, 1.0, 0.84),
	"shop": Color(1.04, 1.03, 1.02),
	"boss": Color(0.88, 0.84, 0.92),
}

var feature: String = ""
var theme_id: String = ""
var room_type: String = ""
var prop_count: int = 0

var _root: Node3D = null
var _obstacles: Array = []        # [{pos: Vector2, radius: float}]
var _flickers: Array = []         # [{light, glow, base, phase, speed}]
var _theme: Dictionary = {}
var _room_tint: Color = Color.WHITE
var _main_building: Node3D = null
var _time: float = 0.0

static var _scene_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


func _ready() -> void:
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	for f in _flickers:
		var li: OmniLight3D = f["light"]
		var gl: MeshInstance3D = f["glow"]
		var base_e: float = float(f["base"])
		var ph: float = float(f["phase"])
		var sp: float = float(f["speed"])
		var k: float = 0.86 + 0.10 * sin(_time * sp + ph) + 0.045 * sin(_time * sp * 2.63 + ph * 1.7)
		if is_instance_valid(li):
			li.light_energy = base_e * k
		if is_instance_valid(gl):
			var base_s: Vector3 = gl.get_meta("base_scale", gl.scale)
			gl.scale = base_s * (0.92 + 0.10 * k)


## 重建整个房间。doors: 本房间存在的门方向数组（"N"/"S"/"W"/"E"）
func apply(theme_id_: String, room_type_: String, has_north: bool = false, doors: Array = []) -> void:
	clear_props()
	theme_id = theme_id_
	room_type = room_type_
	_theme = THEME_STYLE.get(theme_id_, THEME_STYLE["kingdom"])
	_room_tint = ROOM_TINT.get(room_type_, Color.WHITE)
	_root = Node3D.new()
	_root.name = "Diorama"
	add_child(_root)

	_build_ground_and_outer()
	_build_floor()
	_build_walls(has_north, doors)
	match room_type_:
		"treasure":
			feature = "chest"
			_build_treasure()
		"shop":
			feature = "stall"
			_build_shop(has_north)
		"boss":
			feature = "gate"
			_build_boss()
		_:
			feature = "battle"
			_build_battle()
	_set_room_lighting()



## ================================================================ 主题回廊（房间之间的过渡走廊）
## 房间清空后走出门 → 先进入这条 7.6m 宽、约 19m 长的真 3D 走廊（同一套舞台坐标，替换掉房间布景），
## 主角自动向前走，走到尽头才进下一间房。走廊的地面 / 侧墙 / 柱 / 火把 / 战旗 / 摆件全部按当前大层主题换：
##   王国=蓝灰石墙 + 红金地毯 + 盾徽旗；精灵=苔土 + 藤蔓砖 + 敞窗拱墙；
##   矮人=暖石 + 木桶酒桶 + 圆窗；女巫=紫石 + 烛台 + 铁栏窗；魔王=裂墙残垣 + 暗红毯 + 断剑。
const CORRIDOR_HALF_W := 3.8      # 走廊内净宽的一半（净宽 7.6m）
const CORRIDOR_WALL_X := 4.2      # 两侧墙中心线
const CORRIDOR_END_Z := 9.75      # 两端横墙位置（入口 +Z / 出口 -Z）
const CORRIDOR_Z_MIN := -9.95
const CORRIDOR_Z_MAX := 9.95

func build_corridor(theme_id_: String) -> void:
	clear_props()
	theme_id = theme_id_
	room_type = "corridor"
	feature = "corridor"
	_theme = THEME_STYLE.get(theme_id_, THEME_STYLE["kingdom"])
	_room_tint = Color.WHITE
	_root = Node3D.new()
	_root.name = "Corridor"
	add_child(_root)
	_build_corridor()
	_set_corridor_lighting()


func _build_corridor() -> void:
	var wtint: Color = _theme["stone"]
	var ftint: Color = _theme["floor"]
	var wood: Color = _theme["wood"]
	var gold: Color = _theme["gold"]
	var accent: Color = _theme["accent"]
	var bn: String = String(_theme["banner"])
	var bn2: String = String(_theme["banner2"])
	var wsc := Vector3(1.0, WALL_Y * 1.06, 1.0)

	# 外部暗色底板（走廊之外不留引擎空背景）
	_box(Vector3(96.0, 0.2, 70.0), Vector3(0.0, -0.26, -8.0), _theme["outer"], null, Vector3.ZERO, {"ink": 0.0, "no_shadow": true})

	# 地板：2 列 × 6 行 4m 地砖（覆盖 x -4..4，z -14..10）
	var base_model := "floor_tile_large"
	if theme_id == "elf":
		base_model = "floor_dirt_large"
	for c in 2:
		for r in 6:
			var rot: float = float((c * 3 + r * 5) % 4) * PI * 0.5
			_place(base_model, Vector3(-2.0 + 4.0 * c, -0.05, -12.0 + 4.0 * r), rot, Vector3.ONE, ftint, {"ink": 0.7, "shade": 0.62, "no_count": true})

	# 回廊两侧的暗色遗迹：把外围纯黑填成「废墟里的通道」，同时把走廊衬得更深
	var ruin_cols: Array = [[8.0, 0.44], [12.0, 0.34], [16.0, 0.25]]
	for side in [-1.0, 1.0]:
		for i in 5:
			var rz: float = -8.0 + 4.0 * i
			var rot2: float = float((i * 2 + (1 if side > 0.0 else 0)) % 4) * PI * 0.5
			for rc in ruin_cols:
				var rx: float = float(rc[0]) * side
				var bright: float = float(rc[1])
				_place(base_model, Vector3(rx, -0.13, rz), rot2, Vector3.ONE, ftint * Color(bright, bright, bright * 1.12), {"ink": 0.88, "shade": 0.72, "no_count": true})
			var ruin_models: Array = ["wall_broken", "wall_cracked", "wall_pillar", "wall_broken", "wall_cracked"]
			var rry: float = PI * 0.5 * (-side)
			_place(String(ruin_models[i]), Vector3(side * 8.05, -0.14, rz), rry, Vector3(1.0, WALL_Y * 1.20, 1.0), wtint * Color(0.56, 0.56, 0.66), {"ink": 0.96, "shade": 0.82, "no_count": true})
		_place("pillar", Vector3(side * 12.0, -0.15, -6.0), 0.0, Vector3(1.25, 1.3, 1.25), wtint * Color(0.46, 0.46, 0.56), {"ink": 0.96, "no_count": true})
		_place("pillar", Vector3(side * 12.0, -0.15, 2.0), 0.0, Vector3(1.25, 1.3, 1.25), wtint * Color(0.46, 0.46, 0.56), {"ink": 0.96, "no_count": true})
		_place("rubble_large", Vector3(side * 11.6, -0.15, 6.6), 0.3 * side, Vector3(1.05, 1.05, 1.05), wtint * Color(0.44, 0.44, 0.54), {"ink": 0.96, "no_count": true})
		_place("rubble_half", Vector3(side * 6.0, -0.13, 1.2), -0.4 * side, Vector3(0.9, 0.9, 0.9), wtint * Color(0.46, 0.46, 0.56), {"ink": 0.96, "no_count": true})
		_place("rubble_half", Vector3(side * 6.2, -0.13, -4.6), 0.5 * side, Vector3(0.9, 0.9, 0.9), wtint * Color(0.46, 0.46, 0.56), {"ink": 0.96, "no_count": true})
		_place("pillar", Vector3(side * 16.2, -0.15, 5.8), 0.0, Vector3(1.1, 1.25, 1.1), wtint * Color(0.34, 0.34, 0.42), {"ink": 0.96, "no_count": true})
		_place("rubble_large", Vector3(side * 15.8, -0.15, -3.0), -0.25 * side, Vector3(1.0, 1.0, 1.0), wtint * Color(0.34, 0.34, 0.42), {"ink": 0.96, "no_count": true})

	# 中央长毯 + 金色滚边（颜色跟大层主题走）
	var carpet: Color = accent.darkened(0.22)
	var edge: Color = gold * 0.72
	_box(Vector3(2.05, 0.03, 16.6), Vector3(0.0, 0.018, 0.0), carpet, null, Vector3.ZERO, {"ink": 0.5, "no_shadow": true})
	_box(Vector3(0.12, 0.036, 16.6), Vector3(-1.04, 0.019, 0.0), edge, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})
	_box(Vector3(0.12, 0.036, 16.6), Vector3(1.04, 0.019, 0.0), edge, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})
	_box(Vector3(1.4, 0.036, 0.12), Vector3(0.0, 0.019, 8.34), edge, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})
	_box(Vector3(1.4, 0.036, 0.12), Vector3(0.0, 0.019, -8.34), edge, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})

	# 两侧墙（每侧 5 段，4m 一段，z = -8..8），中段用带柱/窗/破墙的变体做出主题差异
	var side_models: Array = ["wall", "wall_pillar", "wall_arched", "wall_pillar", "wall"]
	match theme_id:
		"elf":
			side_models = ["wall_archedwindow_open", "wall_pillar", "wall_archedwindow_open", "wall_pillar", "wall_archedwindow_open"]
		"dwarf":
			side_models = ["wall", "wall_pillar", "wall_window_closed", "wall_pillar", "wall"]
		"witch":
			side_models = ["wall_archedwindow_gated", "wall_pillar", "wall_archedwindow_gated", "wall_pillar", "wall_archedwindow_gated"]
		"demon":
			side_models = ["wall_cracked", "wall_pillar", "wall_broken", "wall_pillar", "wall_cracked"]
	for side in [-1.0, 1.0]:
		var ry: float = PI * 0.5 * (-side)   # 左侧 +90°，右侧 -90°，墙面朝走廊内
		for i in 5:
			var model: String = side_models[i]
			_place(model, Vector3(side * CORRIDOR_WALL_X, 0.0, -8.0 + 4.0 * i), ry, wsc, wtint, {"ink": 0.86, "no_count": true})

	# 两端横墙（入口 +Z 一排、出口 -Z 一排）：3 段，中央是门洞，两侧按主题用拱墙/窗
	var end_side_model := "wall_arched"
	if theme_id == "elf":
		end_side_model = "wall_archedwindow_open"
	elif theme_id == "demon":
		end_side_model = "wall_cracked"
	# 出口端横墙（-Z，面朝 +Z，rot 0）
	_place(end_side_model, Vector3(-4.0, 0.0, -CORRIDOR_END_Z), 0.0, wsc, wtint, {"ink": 0.86, "no_count": true})
	_place("wall_doorway", Vector3(0.0, 0.0, -CORRIDOR_END_Z), 0.0, wsc, wtint, {"ink": 0.86, "no_count": true})
	_place(end_side_model, Vector3(4.0, 0.0, -CORRIDOR_END_Z), 0.0, wsc, wtint, {"ink": 0.86, "no_count": true})
	# 入口端横墙（+Z，面朝 -Z，rot PI）
	_place(end_side_model, Vector3(-4.0, 0.0, CORRIDOR_END_Z), PI, wsc, wtint, {"ink": 0.86, "no_count": true})
	_place("wall_doorway", Vector3(0.0, 0.0, CORRIDOR_END_Z), PI, wsc, wtint, {"ink": 0.86, "no_count": true})
	_place(end_side_model, Vector3(4.0, 0.0, CORRIDOR_END_Z), PI, wsc, wtint, {"ink": 0.86, "no_count": true})

	# 出口门框：两根金柱 + 门楣，标出「这里是出口」
	var frame_col: Color = gold * 0.86
	_box(Vector3(0.18, 3.0, 0.18), Vector3(-1.32, 1.5, -CORRIDOR_END_Z + 0.44), frame_col, null, Vector3.ZERO, {"ink": 0.72})
	_box(Vector3(0.18, 3.0, 0.18), Vector3(1.32, 1.5, -CORRIDOR_END_Z + 0.44), frame_col, null, Vector3.ZERO, {"ink": 0.72})
	_box(Vector3(2.86, 0.2, 0.2), Vector3(0.0, 3.06, -CORRIDOR_END_Z + 0.44), frame_col, null, Vector3.ZERO, {"ink": 0.72})
	# 入口门框：同样两根石柱（暗示来时的路）
	_box(Vector3(0.18, 3.0, 0.18), Vector3(-1.32, 1.5, CORRIDOR_END_Z - 0.44), wtint * 0.9, null, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(0.18, 3.0, 0.18), Vector3(1.32, 1.5, CORRIDOR_END_Z - 0.44), wtint * 0.9, null, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(2.86, 0.2, 0.2), Vector3(0.0, 3.06, CORRIDOR_END_Z - 0.44), wtint * 0.9, null, Vector3.ZERO, {"ink": 0.78})

	# 壁挂火把：两侧交错，z = -4.6 / 0 / 4.6
	var torch_z: Array = [-4.6, 0.0, 4.6]
	for tz in torch_z:
		_wall_torch(Vector3(-CORRIDOR_WALL_X + 0.5, 2.6, float(tz)), PI * 0.5, 1.15, 2.0, 9.5)
		_wall_torch(Vector3(CORRIDOR_WALL_X - 0.5, 2.6, float(tz)), -PI * 0.5, 1.15, 2.0, 9.5)

	# 柱 + 战旗：柱在 z=±5.3，旗在 z=±7.6
	var pillar_model := "pillar_decorated"
	if theme_id == "elf" or theme_id == "witch":
		pillar_model = "pillar"
	for side in [-1.0, 1.0]:
		_place(pillar_model, Vector3(side * 2.92, 0.0, 5.3), 0.0, Vector3(1.0, 1.08, 1.0), wtint, {"ink": 0.88})
		_place("pillar", Vector3(side * 2.92, 0.0, -5.3), 0.0, Vector3(1.0, 1.08, 1.0), wtint, {"ink": 0.88})
		var brot: float = PI * 0.5 * (-side)
		_place(bn, Vector3(side * (CORRIDOR_WALL_X - 0.5), 0.55, 7.6), brot, Vector3(0.92, 0.92, 1.0), Color.WHITE, {"ink": 0.85, "no_count": true})
		_place(bn2, Vector3(side * (CORRIDOR_WALL_X - 0.5), 0.55, -7.6), brot, Vector3(0.92, 0.92, 1.0), Color.WHITE, {"ink": 0.85, "no_count": true})

	# 主题摆件：每层走廊只属于这一层的标志物
	match theme_id:
		"kingdom":
			_place("crates_stacked", Vector3(3.1, 0.0, 8.75), 0.22, Vector3(0.82, 0.82, 0.82), wood, {"ink": 0.86})
			_place("barrel_large", Vector3(-3.1, 0.0, 8.75), 0.0, Vector3(0.86, 0.86, 0.86), wood, {"ink": 0.86})
			_place("sword_shield_gold", Vector3(CORRIDOR_WALL_X - 0.5, 2.2, -5.3), -PI * 0.5, Vector3(0.72, 0.72, 0.72), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})
		"elf":
			_place("floor_tile_small_weeds_A", Vector3(2.7, 0.0, 6.9), 0.2, Vector3(1.0, 1.0, 1.0), Color(1.0, 1.0, 0.9), {"ink": 0.76, "no_count": true})
			_place("floor_tile_small_weeds_A", Vector3(-2.7, 0.0, -6.9), -0.3, Vector3(1.0, 1.0, 1.0), Color(1.0, 1.0, 0.9), {"ink": 0.76, "no_count": true})
			_place("barrel_small", Vector3(3.1, 0.0, 8.75), 0.0, Vector3(0.92, 0.92, 0.92), wood, {"ink": 0.86})
			_place("candle_triple", Vector3(-3.1, 0.0, 8.65), 0.0, Vector3(1.0, 1.0, 1.0), Color.WHITE, {"ink": 0.82})
		"dwarf":
			_place("keg", Vector3(3.05, 0.0, 8.7), 0.1, Vector3(0.95, 0.95, 0.95), wood, {"ink": 0.86})
			_place("barrel_large", Vector3(-3.05, 0.0, 8.75), 0.0, Vector3(0.88, 0.88, 0.88), wood, {"ink": 0.86})
			_place("crates_stacked", Vector3(3.05, 0.0, -8.6), -0.2, Vector3(0.8, 0.8, 0.8), wood, {"ink": 0.86})
			_place("sword_shield_gold", Vector3(-(CORRIDOR_WALL_X - 0.5), 2.2, -5.3), PI * 0.5, Vector3(0.72, 0.72, 0.72), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})
		"witch":
			_place("shelf_small_candles", Vector3(-3.35, 0.0, 8.5), PI * 0.5, Vector3(1.0, 1.0, 1.0), wood, {"ink": 0.85})
			_place("shelf_large", Vector3(3.35, 0.0, -8.4), -PI * 0.5, Vector3(1.0, 1.0, 1.0), wood, {"ink": 0.85})
			_place("candle_triple", Vector3(3.05, 0.0, 8.6), 0.0, Vector3(1.05, 1.05, 1.05), Color.WHITE, {"ink": 0.84})
			_place("candle_triple", Vector3(-3.05, 0.0, -8.55), 0.0, Vector3(1.05, 1.05, 1.05), Color.WHITE, {"ink": 0.84})
		"demon":
			_place("rubble_large", Vector3(3.1, 0.0, 8.5), 0.18, Vector3(0.9, 0.9, 0.9), wtint * 0.86, {"ink": 0.88, "no_count": true})
			_place("rubble_half", Vector3(-3.1, 0.0, 8.6), -0.25, Vector3(0.9, 0.9, 0.9), wtint * 0.86, {"ink": 0.88, "no_count": true})
			_place("sword_shield_broken", Vector3(CORRIDOR_WALL_X - 0.5, 2.2, -5.3), -PI * 0.5, Vector3(0.74, 0.74, 0.74), _tint(Color.WHITE), {"ink": 0.86, "no_count": true})
			_place("floor_tile_small_broken_A", Vector3(2.5, 0.0, 1.6), 0.4, Vector3(1.0, 1.0, 1.0), ftint, {"ink": 0.76, "no_count": true})


func _set_corridor_lighting() -> void:
	var col: Color = _theme["light"]
	var fill: Color = col.lerp(Color(0.92, 0.93, 1.0), 0.5)
	_add_light(Vector3(0.0, 6.2, 1.0), fill, 0.40, 15.0, false, 0.0)
	_add_light(Vector3(0.0, 5.6, -7.2), fill, 0.34, 11.0, false, 0.0)


func clear_props() -> void:
	if _root != null and is_instance_valid(_root):
		remove_child(_root)
		_root.queue_free()
	_root = null
	_obstacles.clear()
	_flickers.clear()
	_main_building = null
	feature = ""
	prop_count = 0


func obstacle_points() -> Array:
	return _obstacles


func main_building() -> Node3D:
	return _main_building


# ================================================================ 基础搭建工具

func _tint(c: Color) -> Color:
	return Color(c.r, c.g, c.b) * Color(_room_tint.r, _room_tint.g, _room_tint.b)


func _scene(model: String) -> PackedScene:
	if _scene_cache.has(model):
		return _scene_cache[model]
	var path: String = KK_DIR + model + ".glb"
	var ps: PackedScene = null
	if ResourceLoader.exists(path):
		ps = load(path) as PackedScene
	_scene_cache[model] = ps
	return ps


## 统一给模型套上手绘材质（保留原贴图/底色），同一模型+染色共用材质
func _style_model(inst: Node3D, model: String, tint: Color, opts: Dictionary = {}) -> void:
	var mat_opts := {
		"ink": float(opts.get("ink", 0.82)),
		"ink_width": float(opts.get("ink_width", 1.7)),
		"shade_floor": float(opts.get("shade", 0.58)),
		"shade_tint": opts.get("shade_tint", Color(0.56, 0.62, 0.86)),
	}
	var base_mul: Color = opts.get("base", Color.WHITE)
	for mi in _all_meshes(inst):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src = mi.get_active_material(s)
			if not (src is BaseMaterial3D):
				continue
			var bm := src as BaseMaterial3D
			var tex: Texture2D = bm.albedo_texture
			var key: String = "%s|%d|%s|%s|%d|%s|%s|%s" % [model, s, bm.albedo_color.to_html(false), tint.to_html(false),
				tex.get_instance_id() if tex != null else 0, base_mul.to_html(false), str(mat_opts["ink"]), str(mat_opts["shade_floor"])]
			var sm: ShaderMaterial = _mat_cache.get(key, null)
			if sm == null:
				sm = ModelStyle.make_toon(tex, bm.albedo_color * base_mul, tint, mat_opts)
				_mat_cache[key] = sm
			mi.set_surface_override_material(s, sm)


func _place(model: String, pos: Vector3, rot_y: float = 0.0, scl: Vector3 = Vector3.ONE, tint: Color = Color.WHITE, opts: Dictionary = {}) -> Node3D:
	var ps := _scene(model)
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation = Vector3(0.0, rot_y, 0.0)
	inst.scale = scl
	_style_model(inst, model, tint, opts)
	_root.add_child(inst)
	if not opts.get("no_count", false):
		prop_count += 1
	return inst


func _all_meshes(node: Node, out: Array = []) -> Array:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_all_meshes(c, out)
	return out


func _add_obstacle(x: float, z: float, radius: float) -> void:
	_obstacles.append({"pos": Vector2(x, z), "radius": radius})


## 无贴图纯色手绘材质（地毯/顶棚/剑等几何体用）
func _flat_mat(col: Color, opts: Dictionary = {}) -> ShaderMaterial:
	var key: String = "flat|%s|%s|%s" % [col.to_html(false), str(opts.get("ink", 0.72)), str(opts.get("glow", 0.0))]
	var sm: ShaderMaterial = _mat_cache.get(key, null)
	if sm == null:
		sm = ModelStyle.make_toon(null, col, Color.WHITE, opts)
		if float(opts.get("glow", 0.0)) > 0.0:
			sm.set_shader_parameter("glow_color", opts.get("glow_color", col))
			sm.set_shader_parameter("glow", float(opts["glow"]))
		_mat_cache[key] = sm
	return sm


func _box(size: Vector3, pos: Vector3, col: Color, parent: Node3D = null, rot: Vector3 = Vector3.ZERO, opts: Dictionary = {}) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _flat_mat(col, opts)
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if opts.get("no_shadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else _root).add_child(mi)
	return mi


func _add_light(pos: Vector3, color: Color, energy: float, range_m: float, flicker: bool = true, glow_size: float = 0.0, parent: Node3D = null) -> OmniLight3D:
	var li := OmniLight3D.new()
	li.position = pos
	li.light_color = color
	li.light_energy = energy
	li.omni_range = range_m
	li.omni_attenuation = 1.15
	li.shadow_enabled = false
	(parent if parent != null else _root).add_child(li)
	var gl: MeshInstance3D = null
	if glow_size > 0.0:
		gl = _glow_quad(pos, color, glow_size, parent)
	if flicker:
		_flickers.append({"light": li, "glow": gl, "base": energy, "phase": randf() * TAU, "speed": randf_range(5.5, 8.5)})
	return li


func _glow_quad(pos: Vector3, color: Color, size: float, parent: Node3D = null) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = GLOW_TEX
	mat.albedo_color = Color(color.r, color.g, color.b, 0.85)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_receive_shadows = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("base_scale", Vector3.ONE)
	(parent if parent != null else _root).add_child(mi)
	return mi


## 壁挂火把：KayKit torch_mounted + OmniLight + 光晕。pos 是墙面挂点，rot_y 让火焰朝向房间。
func _wall_torch(pos: Vector3, rot_y: float, sc: float = 1.0, energy: float = 1.9, range_m: float = 9.0) -> void:
	var t := _place("torch_mounted", pos, rot_y, Vector3.ONE * sc, _tint(Color(1.0, 0.96, 0.9)), {"ink": 0.86})
	if t == null:
		return
	var dir := Vector3(sin(rot_y), 0.0, cos(rot_y))
	var flame_pos: Vector3 = pos + dir * (0.42 * sc) + Vector3(0.0, 0.42 * sc, 0.0)
	var col: Color = _theme["light"]
	_add_light(flame_pos, col, energy, range_m, true, 1.25 * sc)
	_add_ember_sprite(flame_pos + Vector3(0.0, 0.06, 0.0), col, 0.45 * sc)


## 落地火盆：石柱（column）+ 铁火盆（torch_lit）+ 火球 + 大光晕
func _brazier(pos: Vector3, sc: float = 1.0, energy: float = 2.4, range_m: float = 10.5) -> void:
	_place("column", pos, 0.0, Vector3(1.38 * sc, 1.06 * sc, 1.38 * sc), _tint(Color(0.86, 0.84, 0.9)), {"ink": 0.88})
	_place("torch_lit", pos + Vector3(0.0, 2.02 * sc, 0.0), 0.0, Vector3.ONE * (1.85 * sc), _tint(Color(0.95, 0.9, 0.84)), {"ink": 0.86})
	var col: Color = _theme["light"]
	var flame: Vector3 = pos + Vector3(0.0, 3.06 * sc, 0.0)
	# 火球：橙黄自发光球，远景也能一眼认出是火盆
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.26 * sc
	sm.height = 0.62 * sc
	sm.radial_segments = 10
	sm.rings = 6
	orb.mesh = sm
	orb.material_override = _flat_mat(Color(1.0, 0.55, 0.18), {"ink": 0.25, "glow": 2.4, "glow_color": Color(1.0, 0.58, 0.2)})
	orb.position = flame
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(orb)
	_add_light(flame + Vector3(0.0, 0.25, 0.0), col, energy, range_m, true, 2.6 * sc)
	_add_ember_sprite(flame + Vector3(0.0, 0.12, 0.0), Color(1.0, 0.86, 0.5), 0.85 * sc)
	_add_obstacle(pos.x, pos.z, 0.86 * sc)


## 小小的火苗加色贴片（比光晕亮、小，叠在火把顶部）
func _add_ember_sprite(pos: Vector3, color: Color, size: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = GLOW_TEX
	mat.albedo_color = Color(1.0, color.g + 0.25, color.b + 0.3, 0.95)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_receive_shadows = true
	var q := QuadMesh.new()
	q.size = Vector2(size, size * 1.25)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)


# ================================================================ 地面 / 外景 / 墙体

func _build_ground_and_outer() -> void:
	# 场地外的暗色大底板：不让人看见引擎默认空背景，外圈再堆废墟剪影
	var outer: Color = _theme["outer"]
	_box(Vector3(96.0, 0.2, 70.0), Vector3(0.0, -0.26, -8.0), outer, null, Vector3.ZERO, {"ink": 0.0, "no_shadow": true})
	# 北墙两端的残破外塔 + 外圈废墟，填满画面左右上角
	var dark: Color = _tint(Color(0.42, 0.44, 0.56))
	for side in [-1.0, 1.0]:
		_place("wall_pillar", Vector3(side * 21.6, 0.0, -8.2), 0.0, Vector3(1.25, 1.35, 1.25), dark, {"ink": 0.9, "no_count": true})
		_place("rubble_large", Vector3(side * 23.0, 0.0, -3.2), PI * 0.5 * side, Vector3(1.0, 1.1, 1.0), dark, {"ink": 0.9, "no_count": true})
		_place("rubble_half", Vector3(side * 22.3, 0.0, 4.8), PI * 0.5 * side, Vector3(1.0, 1.0, 1.0), dark, {"ink": 0.9, "no_count": true})


func _build_floor() -> void:
	var base_model := "floor_tile_large"
	var ftint: Color = _tint(_theme["floor"])
	if room_type == "shop":
		base_model = "floor_wood_large"
		ftint = Color(0.56, 0.64, 0.72)
	elif theme_id == "elf":
		base_model = "floor_dirt_large"
	for c in 9:
		for r in 5:
			var rot: float = float((c * 3 + r * 5) % 4) * PI * 0.5
			_place(base_model, Vector3(-16.0 + 4.0 * c, -0.05, -8.0 + 4.0 * r), rot, Vector3.ONE, ftint, {"ink": 0.7, "shade": 0.62, "no_count": true})

	var inlay_tint: Color = ftint * Color(0.95, 0.96, 1.0)
	if room_type == "battle" or room_type == "start":
		_build_tile_inlay(6, 4, inlay_tint, [Vector2i(0, 0), Vector2i(5, 0), Vector2i(0, 3), Vector2i(5, 3)])
	elif room_type == "boss":
		_build_tile_inlay(8, 6, _tint(Color(0.56, 0.52, 0.64)), [Vector2i(0, 0), Vector2i(7, 0), Vector2i(0, 5), Vector2i(7, 5)])


## 中央 2m 小砖拼花（铺在大砖上 1.4cm，纯视觉）
func _build_tile_inlay(cols: int, rows: int, tint: Color, deco_cells: Array) -> void:
	var x0: float = -float(cols) * 1.0 + 1.0
	var z0: float = -float(rows) * 1.0 + 1.0
	for cx in cols:
		for cz in rows:
			var model := "floor_tile_small"
			var t: Color = tint
			if (cx + cz) % 2 == 1:
				t = tint * Color(0.94, 0.94, 0.97)
			_place(model, Vector3(x0 + cx * 2.0, -0.038, z0 + cz * 2.0), 0.0, Vector3.ONE, t, {"ink": 0.74, "shade": 0.66, "no_count": true})


## 北墙 9 段（x=-16..16）、东西墙各 5 段（z=-8..8）；门洞处换 wall_doorway
func _build_walls(has_north: bool, doors: Array) -> void:
	var wtint: Color = _tint(_theme["stone"])
	var wsc := Vector3(1.0, WALL_Y, 1.0)
	var north: Array = []
	match room_type:
		"boss":
			north = ["wall", "wall", "wall_pillar", "wall_arched", "wall_gated", "wall_arched", "wall_pillar", "wall", "wall"]
		"treasure":
			north = ["wall", "wall", "wall_pillar", "wall_arched", "wall_arched", "wall_arched", "wall_pillar", "wall", "wall"]
		"shop":
			north = ["wall", "wall_window_closed", "wall", "wall_arched", "wall_arched", "wall_arched", "wall", "wall_window_closed", "wall"]
		_:
			north = ["wall", "wall_pillar", "wall", "wall_arched", "wall_arched", "wall_arched", "wall", "wall_pillar", "wall"]
	if has_north:
		north[4] = "wall_doorway"
	for i in 9:
		var model: String = north[i]
		var x: float = -16.0 + 4.0 * i
		var z_off: float = -0.12 if model == "wall_pillar" else 0.0
		var sc: Vector3 = wsc
		if model == "wall_gated":
			sc = Vector3(1.28, WALL_Y * 1.08, 1.3)
			z_off = -0.05
		if model == "wall_gated":
			_place(model, Vector3(x, 0.0, WALL_NZ + z_off), 0.0, sc, wtint * 1.42, {"ink": 0.9, "no_count": true})
		else:
			_place(model, Vector3(x, 0.0, WALL_NZ + z_off), 0.0, sc, wtint, {"ink": 0.86, "no_count": true})

	# 东西墙：W 侧 rot_y=+90°，E 侧 rot_y=-90°，让 +Z 墙面朝房间内
	for side in [-1.0, 1.0]:
		var ry: float = PI * 0.5 * (-side)   # side=-1(W) → +90°; side=+1(E) → -90°
		var has_side_door: bool = (doors.has("W") and side < 0.0) or (doors.has("E") and side > 0.0)
		for j in 5:
			var model2 := "wall"
			if j == 2:
				model2 = "wall_doorway" if has_side_door else "wall_arched"
			elif room_type == "boss" and j == 1:
				model2 = "wall_pillar"
			_place(model2, Vector3(side * WALL_SIDE_X, 0.0, -8.0 + 4.0 * j), ry, wsc, wtint, {"ink": 0.86, "no_count": true})

	# 北墙角柱压边（把墙顶和侧墙接缝收干净）
	for side in [-1.0, 1.0]:
		_place("wall_pillar", Vector3(side * 18.4, 0.0, WALL_NZ - 0.02), 0.0, Vector3(1.0, WALL_Y * 1.04, 1.0), _tint(_theme["stone"]) * 1.04, {"ink": 0.86, "no_count": true})


# ================================================================ 房型 A：起点 / 战斗房

func _build_battle() -> void:
	var wtint: Color = _tint(_theme["stone"])
	var rtint: Color = _tint(_theme["wood"])
	var bn: String = String(_theme["banner"])
	var bn2: String = String(_theme["banner2"])

	# 北墙正面：盾徽大旗 + 交叉剑盾
	_place(bn, Vector3(0.0, 0.55, WALL_NZ + 0.52), 0.0, Vector3(1.15, 1.15, 1.0), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})
	_place("sword_shield_gold", Vector3(-4.0, 2.25, WALL_NZ + 0.5), 0.0, Vector3(0.78, 0.78, 0.78), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})
	_place("sword_shield_gold", Vector3(4.0, 2.25, WALL_NZ + 0.5), 0.0, Vector3(0.78, 0.78, 0.78), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})
	_place(bn2, Vector3(-8.3, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.0, 1.0, 1.0), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})
	_place(bn2, Vector3(8.3, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.0, 1.0, 1.0), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})

	# 壁挂火把：北墙 ±6.9、东西墙 ±4
	_wall_torch(Vector3(-6.7, 2.55, WALL_NZ + 0.5), 0.0, 1.15, 2.0, 10.0)
	_wall_torch(Vector3(6.7, 2.55, WALL_NZ + 0.5), 0.0, 1.15, 2.0, 10.0)
	_wall_torch(Vector3(-WALL_SIDE_X + 0.5, 2.6, -4.0), PI * 0.5, 1.1, 1.8, 9.0)
	_wall_torch(Vector3(-WALL_SIDE_X + 0.5, 2.6, 4.0), PI * 0.5, 1.1, 1.8, 9.0)
	_wall_torch(Vector3(WALL_SIDE_X - 0.5, 2.6, -4.0), -PI * 0.5, 1.1, 1.8, 9.0)
	_wall_torch(Vector3(WALL_SIDE_X - 0.5, 2.6, 4.0), -PI * 0.5, 1.1, 1.8, 9.0)

	# 柱廊：远柱 2 根（镶金柱头）+ 近柱 2 根（普通柱），给房间拉出纵深
	_place("pillar_decorated", Vector3(-10.8, 0.0, -6.2), 0.0, Vector3(1.0, 1.16, 1.0), wtint, {"ink": 0.88})
	_place("pillar_decorated", Vector3(10.8, 0.0, -6.2), 0.0, Vector3(1.0, 1.16, 1.0), wtint, {"ink": 0.88})
	_add_obstacle(-10.8, -6.2, 1.1)
	_add_obstacle(10.8, -6.2, 1.1)
	_place("pillar", Vector3(-14.6, 0.0, 4.6), 0.0, Vector3(1.0, 1.06, 1.0), wtint, {"ink": 0.88})
	_place("pillar", Vector3(14.6, 0.0, 4.6), 0.0, Vector3(1.0, 1.06, 1.0), wtint, {"ink": 0.88})
	_add_obstacle(-14.6, 4.6, 1.0)
	_add_obstacle(14.6, 4.6, 1.0)

	# 火盆：中景两侧（主光源）
	_brazier(Vector3(-5.6, 0.0, -5.9), 1.0, 2.5, 11.0)
	_brazier(Vector3(5.6, 0.0, -5.9), 1.0, 2.5, 11.0)

	# 角落杂物：木桶 + 木箱，打破四面墙的空旷感
	_place("crates_stacked", Vector3(-15.6, 0.0, -7.5), 0.25, Vector3(0.86, 0.86, 0.86), rtint, {"ink": 0.86})
	_add_obstacle(-15.6, -7.5, 1.35)
	_place("barrel_large", Vector3(15.9, 0.0, -7.6), 0.0, Vector3(0.9, 0.9, 0.9), rtint, {"ink": 0.86})
	_place("barrel_small", Vector3(14.4, 0.0, -8.1), 0.0, Vector3(0.95, 0.95, 0.95), rtint, {"ink": 0.86})
	_add_obstacle(15.2, -7.8, 1.2)
	_place("rubble_half", Vector3(-15.7, 0.0, 7.4), 0.35, Vector3(0.9, 0.9, 0.9), wtint * 0.9, {"ink": 0.88, "no_count": true})
	_place("rubble_half", Vector3(15.7, 0.0, 7.4), -0.35, Vector3(0.9, 0.9, 0.9), wtint * 0.9, {"ink": 0.88, "no_count": true})


# ================================================================ 房型 B：宝箱房

func _build_treasure() -> void:
	var wtint: Color = _tint(_theme["stone"])
	var gold: Color = _theme["gold"]

	# 北墙：三面拱形壁龛 + 暗红战旗
	var btone := Color(0.84, 0.76, 0.78)
	_place("banner_shield_red", Vector3(0.0, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.2, 1.2, 1.0), btone, {"ink": 0.85, "no_count": true})
	_place("banner_shield_red", Vector3(-7.8, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.05, 1.05, 1.0), btone, {"ink": 0.85, "no_count": true})
	_place("banner_red", Vector3(7.8, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.05, 1.05, 1.0), btone, {"ink": 0.85, "no_count": true})
	_place("keyring_hanging", Vector3(-3.2, 3.3, WALL_NZ + 0.5), 0.0, Vector3(1.2, 1.2, 1.0), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})

	_wall_torch(Vector3(-6.4, 2.55, WALL_NZ + 0.5), 0.0, 1.15, 2.0, 10.0)
	_wall_torch(Vector3(6.4, 2.55, WALL_NZ + 0.5), 0.0, 1.15, 2.0, 10.0)
	_wall_torch(Vector3(-WALL_SIDE_X + 0.5, 2.6, -3.0), PI * 0.5, 1.1, 1.8, 9.0)
	_wall_torch(Vector3(WALL_SIDE_X - 0.5, 2.6, -3.0), -PI * 0.5, 1.1, 1.8, 9.0)

	# 宝箱高台：双层圆台 + 金边
	var stone_col: Color = _tint(_theme["stone"]) * Color(0.56, 0.54, 0.52)
	var c1 := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.95
	cm.bottom_radius = 3.1
	cm.height = 0.12
	cm.radial_segments = 24
	cm.rings = 1
	c1.mesh = cm
	c1.material_override = _flat_mat(stone_col * 0.82, {"ink": 0.8})
	c1.position = Vector3(0.0, 0.06, -2.6)
	_root.add_child(c1)
	var c2 := MeshInstance3D.new()
	var cm2 := CylinderMesh.new()
	cm2.top_radius = 2.25
	cm2.bottom_radius = 2.4
	cm2.height = 0.16
	cm2.radial_segments = 24
	cm2.rings = 1
	c2.mesh = cm2
	c2.material_override = _flat_mat(stone_col, {"ink": 0.8})
	c2.position = Vector3(0.0, 0.19, -2.6)
	_root.add_child(c2)
	var trim := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 2.3
	tm.bottom_radius = 2.3
	tm.height = 0.045
	tm.radial_segments = 24
	tm.rings = 1
	trim.mesh = tm
	trim.material_override = _flat_mat(Color(0.46, 0.37, 0.26), {"ink": 0.55})
	trim.position = Vector3(0.0, 0.28, -2.6)
	_root.add_child(trim)

	# 宝箱前的红金礼毯，从高台一直铺向房间中部
	_box(Vector3(2.9, 0.03, 6.2), Vector3(0.0, 0.018, 3.3), Color(0.42, 0.08, 0.09), null, Vector3.ZERO, {"ink": 0.5, "no_shadow": true})
	_box(Vector3(0.14, 0.036, 6.2), Vector3(-1.48, 0.019, 3.3), gold * 0.8, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})
	_box(Vector3(0.14, 0.036, 6.2), Vector3(1.48, 0.019, 3.3), gold * 0.8, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})

	# 主建筑：金宝箱（放大到 2.3m 宽）
	var chest := _place("chest_gold", Vector3(0.0, 0.27, -2.6), 0.0, Vector3(1.65, 1.65, 1.65), _tint(Color(1.0, 0.97, 0.9)), {"ink": 0.86})
	_main_building = chest
	_add_obstacle(0.0, -2.6, 1.75)
	# 宝箱暖光：补光灯 + 轻光晕（不要糊成一个大亮斑）
	_add_light(Vector3(0.0, 2.9, -1.0), Color(1.0, 0.88, 0.72), 0.9, 9.0, true, 1.2)
	_add_light(Vector3(0.0, 0.7, -3.9), gold.lerp(Color(1.0, 0.82, 0.62), 0.5), 0.6, 4.5, false, 0.0)

	# 金币堆 / 箱子散落在高台周围
	_place("coin_stack_large", Vector3(-2.9, 0.0, -2.2), 0.3, Vector3(0.72, 0.72, 0.72), _tint(Color(1.0, 0.92, 0.7)), {"ink": 0.8})
	_place("coin_stack_medium", Vector3(2.8, 0.0, -2.5), -0.4, Vector3(0.8, 0.8, 0.8), _tint(Color(1.0, 0.92, 0.7)), {"ink": 0.8})
	_place("coin_stack_medium", Vector3(2.2, 0.0, -0.9), 0.8, Vector3(0.62, 0.62, 0.62), _tint(Color(1.0, 0.92, 0.7)), {"ink": 0.8})
	_place("coin", Vector3(-1.8, 0.08, -0.8), 0.4, Vector3(1.0, 1.0, 1.0), _tint(Color(1.0, 0.92, 0.7)), {"ink": 0.75, "no_count": true})
	_place("coin", Vector3(-2.01, 0.14, -0.73), 1.1, Vector3(1.0, 1.0, 1.0), _tint(Color(1.0, 0.92, 0.7)), {"ink": 0.75, "no_count": true})
	_place("coin", Vector3(1.55, 0.08, -1.2), 0.2, Vector3(1.0, 1.0, 1.0), _tint(Color(1.0, 0.92, 0.7)), {"ink": 0.75, "no_count": true})

	# 两侧陪衬：金边柱 + 木箱 + 大桶 + 三头烛台
	_place("pillar_decorated", Vector3(-7.2, 0.0, -6.0), 0.0, Vector3(0.95, 1.12, 0.95), wtint, {"ink": 0.88})
	_place("pillar_decorated", Vector3(7.2, 0.0, -6.0), 0.0, Vector3(0.95, 1.12, 0.95), wtint, {"ink": 0.88})
	_add_obstacle(-7.2, -6.0, 1.25)
	_add_obstacle(7.2, -6.0, 1.25)
	_place("chest", Vector3(-11.6, 0.0, -7.6), 0.25, Vector3(1.05, 1.05, 1.05), _tint(_theme["wood"]), {"ink": 0.86})
	_add_obstacle(-11.6, -7.6, 1.2)
	_place("crates_stacked", Vector3(11.8, 0.0, -7.5), -0.3, Vector3(0.85, 0.85, 0.85), _tint(_theme["wood"]), {"ink": 0.86})
	_add_obstacle(11.8, -7.5, 1.35)
	_place("barrel_large", Vector3(15.4, 0.0, -6.6), 0.0, Vector3(0.86, 0.86, 0.86), _tint(_theme["wood"]), {"ink": 0.86})
	_add_obstacle(15.4, -6.6, 1.1)
	_place("trunk_large_A", Vector3(-14.6, 0.0, -3.4), 0.5, Vector3(1.0, 1.0, 1.0), _tint(_theme["wood"]), {"ink": 0.86})
	_add_obstacle(-14.6, -3.4, 1.1)
	_place("candle_triple", Vector3(-4.4, 0.0, -4.8), 0.0, Vector3(1.5, 1.5, 1.5), _tint(Color(1.0, 0.96, 0.85)), {"ink": 0.8, "no_count": true})
	_place("candle_triple", Vector3(4.4, 0.0, -4.8), 0.0, Vector3(1.5, 1.5, 1.5), _tint(Color(1.0, 0.96, 0.85)), {"ink": 0.8, "no_count": true})
	_add_light(Vector3(-4.4, 1.25, -4.8), gold, 1.0, 5.5, true, 0.8)
	_add_light(Vector3(4.4, 1.25, -4.8), gold, 1.0, 5.5, true, 0.8)


# ================================================================ 房型 C：商店房

func _build_shop(has_north: bool) -> void:
	var wtint: Color = _tint(_theme["stone"])
	var wt: Color = _tint(_theme["wood"])
	var accent: Color = Color(0.68, 0.21, 0.18)
	var gold: Color = _theme["gold"]
	var cream := Color(0.92, 0.87, 0.74)
	var sx: float = 4.6 if has_north else 0.0

	# 红金地毯（从房间中部一直铺到摊位前）
	_box(Vector3(3.5, 0.03, 6.8), Vector3(0.0, 0.018, 0.2), Color(0.40, 0.085, 0.095), null, Vector3.ZERO, {"ink": 0.5, "no_shadow": true})
	_box(Vector3(0.14, 0.036, 6.8), Vector3(-1.70, 0.019, 0.2), gold * 0.8, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})
	_box(Vector3(0.14, 0.036, 6.8), Vector3(1.70, 0.019, 0.2), gold * 0.8, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})

	# 北墙装饰：商旗（暗红）+ 墙上钥匙挂件 + 零散火把
	var btone2 := Color(0.84, 0.76, 0.78)
	_place("banner_shield_red", Vector3(-6.6, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.1, 1.1, 1.0), btone2, {"ink": 0.85, "no_count": true})
	_place("banner_red", Vector3(9.6, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.0, 1.0, 1.0), btone2, {"ink": 0.85, "no_count": true})
	_place("keyring_hanging", Vector3(-3.6, 3.4, WALL_NZ + 0.5), 0.0, Vector3(1.2, 1.2, 1.0), _tint(Color.WHITE), {"ink": 0.85, "no_count": true})
	_wall_torch(Vector3(-11.4, 2.55, WALL_NZ + 0.5), 0.0, 1.1, 1.9, 9.5)
	_wall_torch(Vector3(13.0, 2.55, WALL_NZ + 0.5), 0.0, 1.1, 1.9, 9.5)
	_wall_torch(Vector3(-WALL_SIDE_X + 0.5, 2.6, 2.8), PI * 0.5, 1.1, 1.8, 9.0)
	_wall_torch(Vector3(WALL_SIDE_X - 0.5, 2.6, 2.8), -PI * 0.5, 1.1, 1.8, 9.0)

	# ===== 主建筑：带顶棚的木制摊位 =====
	var stall := Node3D.new()
	stall.name = "MerchantStall"
	stall.position = Vector3(sx, 0.0, 0.0)
	_root.add_child(stall)
	_main_building = stall

	# 柜台（长桌 + 桌布，旋转 90° 横放）
	var counter := _place("table_long_tablecloth", Vector3(sx, 0.0, -7.15), PI * 0.5, Vector3(1.32, 1.22, 1.32), Color(0.70, 0.64, 0.60), {"ink": 0.86})
	if counter != null:
		_root.remove_child(counter)
		stall.add_child(counter)
		counter.position = Vector3(0.0, 0.0, -7.15)
	var counter_top: float = 1.22

	# 四根木柱
	for px in [-2.82, 2.82]:
		for pz in [-8.52, -5.62]:
			var post := _box(Vector3(0.17, 3.5, 0.17), Vector3(sx + px, 1.75, pz), Color(0.30, 0.19, 0.11), stall, Vector3.ZERO, {"ink": 0.8})
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# 顶棚横梁 + 条纹遮阳篷（6 条布，红/米白相间，向前倾斜）
	_box(Vector3(6.3, 0.14, 0.16), Vector3(sx, 3.42, -8.5), Color(0.28, 0.17, 0.10), stall, Vector3.ZERO, {"ink": 0.8})
	_box(Vector3(6.3, 0.14, 0.16), Vector3(sx, 3.34, -5.65), Color(0.28, 0.17, 0.10), stall, Vector3.ZERO, {"ink": 0.8})
	var roof := Node3D.new()
	roof.position = Vector3(sx, 3.42, -7.08)
	roof.rotation_degrees = Vector3(7.0, 0.0, 0.0)
	_root.add_child(roof)
	for i in 6:
		var col: Color = accent if i % 2 == 0 else cream
		var strip := _box(Vector3(1.08, 0.12, 3.35), Vector3(sx - 2.7 + i * 1.08, 3.42, -7.08), col, roof, Vector3.ZERO, {"ink": 0.72})
		strip.position = Vector3(-2.7 + i * 1.08, 0.0, 0.0)
	# 前檐垂边（波浪布头）
	for i in 6:
		var col2: Color = cream if i % 2 == 0 else accent
		_box(Vector3(1.0, 0.34, 0.06), Vector3(sx - 2.7 + i * 1.08, 3.06, -5.56), col2, null, Vector3.ZERO, {"ink": 0.7})

	# 柜台上的货品：食物、酒瓶、金币、蜡烛、盘子
	_place("plate_food_A", Vector3(sx - 1.65, counter_top, -7.02), 0.2, Vector3(0.78, 0.78, 0.78), _tint(Color(1.0, 0.95, 0.88)), {"ink": 0.82})
	_place("bottle_A_green", Vector3(sx - 0.72, counter_top, -6.95), 0.0, Vector3(0.85, 0.85, 0.85), _tint(Color(1.0, 0.98, 0.92)), {"ink": 0.82})
	_place("bottle_A_brown", Vector3(sx + 0.7, counter_top, -7.0), 0.5, Vector3(0.85, 0.85, 0.85), _tint(Color(1.0, 0.98, 0.92)), {"ink": 0.82})
	_place("coin_stack_medium", Vector3(sx + 1.55, counter_top, -7.05), 0.3, Vector3(0.52, 0.52, 0.52), _tint(Color(1.0, 0.92, 0.7)), {"ink": 0.8})
	_place("candle_triple", Vector3(sx + 2.25, counter_top, -7.2), 0.0, Vector3(0.9, 0.9, 0.9), _tint(Color(1.0, 0.96, 0.88)), {"ink": 0.8})
	_place("plate_stack", Vector3(sx - 2.3, counter_top, -7.25), 0.0, Vector3(0.6, 0.6, 0.6), _tint(Color(1.0, 0.95, 0.88)), {"ink": 0.8})

	# 后场堆货
	_place("crates_stacked", Vector3(sx - 4.1, 0.0, -7.7), 0.2, Vector3(0.82, 0.82, 0.82), wt, {"ink": 0.86})
	_add_obstacle(sx - 4.1, -7.7, 1.3)
	_place("barrel_large", Vector3(sx + 4.2, 0.0, -7.65), 0.0, Vector3(0.88, 0.88, 0.88), wt, {"ink": 0.86})
	_place("barrel_small_stack", Vector3(sx + 4.3, 0.0, -5.85), 0.0, Vector3(0.82, 0.82, 0.82), wt, {"ink": 0.86})
	_add_obstacle(sx + 4.2, -7.1, 1.5)
	_place("keg", Vector3(sx - 4.1, 0.0, -5.8), 0.0, Vector3(0.72, 0.72, 0.72), wt, {"ink": 0.86})
	_add_obstacle(sx - 4.1, -5.8, 0.95)

	# 摊位招牌：挂在遮阳篷前沿下方、向上仰 30° 正对斜俯视镜头
	var sign_root := Node3D.new()
	sign_root.name = "ShopSignPivot"
	sign_root.position = Vector3(sx, 2.96, -5.10)
	sign_root.rotation_degrees = Vector3(-32.0, 0.0, 0.0)
	_root.add_child(sign_root)
	var sign_board := _box(Vector3(3.5, 0.96, 0.1), Vector3.ZERO, Color(0.24, 0.15, 0.09), sign_root, Vector3.ZERO, {"ink": 0.84})
	sign_board.name = "ShopSign"
	_box(Vector3(3.34, 0.11, 0.13), Vector3(0.0, 0.43, 0.01), gold * 0.86, sign_root, Vector3.ZERO, {"ink": 0.6})
	_box(Vector3(3.34, 0.11, 0.13), Vector3(0.0, -0.43, 0.01), gold * 0.86, sign_root, Vector3.ZERO, {"ink": 0.6})
	for pxl in [-1.68, 1.68]:
		_box(Vector3(0.11, 0.9, 0.13), Vector3(pxl, 0.0, 0.01), gold * 0.82, sign_root, Vector3.ZERO, {"ink": 0.6})
	var sign_lb := Label3D.new()
	sign_lb.name = "ShopSignLabel"
	sign_lb.text = "杂 货 铺"
	sign_lb.font = Fx.label_font()
	sign_lb.font_size = 96
	sign_lb.pixel_size = 0.0070
	sign_lb.outline_size = 22
	sign_lb.modulate = Color(1.0, 0.87, 0.45)
	sign_lb.outline_modulate = Color(0.10, 0.06, 0.03)
	sign_lb.position = Vector3(0.0, 0.0, 0.08)
	sign_root.add_child(sign_lb)

	# 悬挂灯笼（两侧暖光）
	for lx in [-2.7, 2.7]:
		var lantern := _glow_quad(Vector3(sx + lx, 2.78, -5.72), Color(1.0, 0.80, 0.46), 1.35)
		lantern.name = "LanternGlow"
		_add_light(Vector3(sx + lx, 2.75, -5.72), Color(1.0, 0.90, 0.76), 1.7, 8.5, true, 0.0)
	_box(Vector3(0.06, 0.5, 0.06), Vector3(sx - 2.7, 3.08, -5.72), Color(0.2, 0.14, 0.08), null, Vector3.ZERO, {"ink": 0.6})
	_box(Vector3(0.06, 0.5, 0.06), Vector3(sx + 2.7, 3.08, -5.72), Color(0.2, 0.14, 0.08), null, Vector3.ZERO, {"ink": 0.6})
	_add_light(Vector3(sx, 2.6, -6.9), Color(1.0, 0.93, 0.82), 1.8, 10.5, true, 0.0)

	# 摊位前左右两张小展示桌（摆药水与财宝，充当「货架」）
	var dl_x: float = -6.0
	var dr_x: float = sx + 5.6 if has_north else 6.2
	for side_x in [dl_x, dr_x]:
		_place("table_medium", Vector3(side_x, 0.0, -4.9), 0.15, Vector3(1.05, 1.0, 1.05), Color(0.66, 0.60, 0.56), {"ink": 0.86})
		_place("bottle_A_green", Vector3(side_x - 0.5, 1.0, -5.0), 0.0, Vector3(0.8, 0.8, 0.8), _tint(Color(1.0, 0.98, 0.92)), {"ink": 0.82, "no_count": true})
		_place("bottle_A_brown", Vector3(side_x + 0.45, 1.0, -4.75), 0.6, Vector3(0.75, 0.75, 0.75), _tint(Color(1.0, 0.98, 0.92)), {"ink": 0.82, "no_count": true})
		_place("plate_food_A", Vector3(side_x, 1.0, -5.15), 0.4, Vector3(0.55, 0.55, 0.55), _tint(Color(1.0, 0.95, 0.88)), {"ink": 0.82, "no_count": true})
		_place("candle_triple", Vector3(side_x + 0.86, 1.0, -5.2), 0.0, Vector3(0.7, 0.7, 0.7), _tint(Color(1.0, 0.96, 0.88)), {"ink": 0.8, "no_count": true})
		_add_obstacle(side_x, -4.9, 1.35)
		_add_light(Vector3(side_x, 1.75, -5.0), Color(1.0, 0.90, 0.76), 0.85, 5.0, true, 0.5)
	# 摊位前木桶 + 小木箱
	_place("barrel_small", Vector3(sx - 3.45, 0.0, -4.9), 0.0, Vector3(0.95, 0.95, 0.95), wt, {"ink": 0.86})
	_place("box_large", Vector3(sx + 3.6, 0.0, -4.7), 0.25, Vector3(0.68, 0.68, 0.68), wt, {"ink": 0.86})
	_add_obstacle(sx + 3.6, -4.7, 0.85)
	_place("crates_stacked", Vector3(-12.2, 0.0, -7.6), 0.2, Vector3(0.82, 0.82, 0.82), wt, {"ink": 0.86})
	_add_obstacle(-12.2, -7.6, 1.3)
	_place("barrel_large", Vector3(15.6, 0.0, -7.4), 0.0, Vector3(0.86, 0.86, 0.86), wt, {"ink": 0.86})
	_place("pillar", Vector3(-15.2, 0.0, 4.4), 0.0, Vector3(0.95, 1.04, 0.95), wtint, {"ink": 0.88})
	_place("pillar", Vector3(15.2, 0.0, 4.4), 0.0, Vector3(0.95, 1.04, 0.95), wtint, {"ink": 0.88})
	_add_obstacle(-15.2, 4.4, 1.0)
	_add_obstacle(15.2, 4.4, 1.0)
	# 门口旁的小烛台
	_place("candle_triple", Vector3(-8.8, 0.0, -8.2), 0.0, Vector3(1.25, 1.25, 1.25), _tint(Color(1.0, 0.96, 0.88)), {"ink": 0.8, "no_count": true})


# ================================================================ 房型 D：BOSS 房

func _build_boss() -> void:
	var wtint: Color = _tint(_theme["stone"]) * Color(0.92, 0.9, 0.96)
	var wt: Color = _tint(_theme["wood"])
	var accent: Color = _theme["accent"]
	var gold: Color = _theme["gold"]

	# 红金长毯直通王座巨门
	_box(Vector3(2.7, 0.03, 11.2), Vector3(0.0, 0.02, 0.4), Color(0.36, 0.06, 0.08), null, Vector3.ZERO, {"ink": 0.5, "no_shadow": true})
	_box(Vector3(0.14, 0.036, 11.2), Vector3(-1.38, 0.021, 0.4), gold * 0.8, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})
	_box(Vector3(0.14, 0.036, 11.2), Vector3(1.38, 0.021, 0.4), gold * 0.8, null, Vector3.ZERO, {"ink": 0.4, "no_shadow": true})

	# 北墙：巨门 + 阶梯 + 巨型战旗
	var stairs := _place("stairs", Vector3(0.0, 0.0, -6.4), PI, Vector3(0.95, 0.52, 0.6), Color(1.12, 1.06, 1.16), {"ink": 0.88})
	_add_obstacle(0.0, -7.3, 2.5)
	# 巨门前的暗红辉光（说明这是最终 BOSS 房）
	_add_light(Vector3(0.0, 2.8, -7.4), Color(1.0, 0.34, 0.22), 1.6, 10.5, true, 2.2)
	var btone3 := Color(0.82, 0.72, 0.74)
	for bx in [-5.9, 5.9]:
		_place("banner_red", Vector3(bx, 0.68, WALL_NZ + 0.52), 0.0, Vector3(1.35, 1.35, 1.0), btone3, {"ink": 0.85, "no_count": true})
	for bx in [-10.6, 10.6]:
		_place("banner_red", Vector3(bx, 0.66, WALL_NZ + 0.52), 0.0, Vector3(1.15, 1.15, 1.0), btone3, {"ink": 0.85, "no_count": true})
	_place("sword_shield_broken", Vector3(-12.9, 2.35, WALL_NZ + 0.5), 0.05, Vector3(0.9, 0.9, 0.9), _tint(Color(0.9, 0.86, 0.9)), {"ink": 0.86, "no_count": true})
	_place("sword_shield_broken", Vector3(12.9, 2.35, WALL_NZ + 0.5), -0.05, Vector3(0.9, 0.9, 0.9), _tint(Color(0.9, 0.86, 0.9)), {"ink": 0.86, "no_count": true})
	_wall_torch(Vector3(-3.35, 2.7, WALL_NZ + 0.5), 0.0, 1.3, 2.0, 10.0)
	_wall_torch(Vector3(3.35, 2.7, WALL_NZ + 0.5), 0.0, 1.3, 2.0, 10.0)
	_wall_torch(Vector3(-WALL_SIDE_X + 0.5, 2.7, -4.0), PI * 0.5, 1.25, 2.0, 10.0)
	_wall_torch(Vector3(-WALL_SIDE_X + 0.5, 2.7, 4.0), PI * 0.5, 1.25, 2.0, 10.0)
	_wall_torch(Vector3(WALL_SIDE_X - 0.5, 2.7, -4.0), -PI * 0.5, 1.25, 2.0, 10.0)
	_wall_torch(Vector3(WALL_SIDE_X - 0.5, 2.7, 4.0), -PI * 0.5, 1.25, 2.0, 10.0)

	# 巨柱：后场两根雕饰巨柱（1.4 倍高）+ 前场两根普通柱
	_place("pillar_decorated", Vector3(-7.9, 0.0, -5.8), 0.0, Vector3(1.25, 1.34, 1.25), wtint, {"ink": 0.9})
	_place("pillar_decorated", Vector3(7.9, 0.0, -5.8), 0.0, Vector3(1.25, 1.34, 1.25), wtint, {"ink": 0.9})
	_add_obstacle(-7.9, -5.8, 1.55)
	_add_obstacle(7.9, -5.8, 1.55)
	_place("pillar", Vector3(-14.6, 0.0, 4.2), 0.0, Vector3(1.05, 1.15, 1.05), wtint, {"ink": 0.9})
	_place("pillar", Vector3(14.6, 0.0, 4.2), 0.0, Vector3(1.05, 1.15, 1.05), wtint, {"ink": 0.9})
	_add_obstacle(-14.6, 4.2, 1.15)
	_add_obstacle(14.6, 4.2, 1.15)

	# 四座大火盆（红橙光，BOSS 房主光源）
	_brazier(Vector3(-5.0, 0.0, -4.3), 1.15, 2.9, 12.0)
	_brazier(Vector3(5.0, 0.0, -4.3), 1.15, 2.9, 12.0)
	_brazier(Vector3(-15.0, 0.0, -6.2), 0.95, 2.2, 9.5)
	_brazier(Vector3(15.0, 0.0, -6.2), 0.95, 2.2, 9.5)
	_brazier(Vector3(-15.8, 0.0, 3.6), 0.9, 1.8, 8.5)
	_brazier(Vector3(15.8, 0.0, 3.6), 0.9, 1.8, 8.5)

	# 残破装饰：断剑盾、瓦砾堆、木桶
	_place("sword_shield_broken", Vector3(-10.4, 0.0, 0.4), 0.7, Vector3(1.0, 1.0, 1.0), wtint, {"ink": 0.86})
	_place("sword_shield_broken", Vector3(10.6, 0.0, 1.2), -0.6, Vector3(1.0, 1.0, 1.0), wtint, {"ink": 0.86})
	_place("rubble_half", Vector3(-16.2, 0.0, 7.0), 0.35, Vector3(0.95, 0.95, 0.95), wtint * 0.82, {"ink": 0.88, "no_count": true})
	_place("rubble_half", Vector3(16.2, 0.0, 7.0), -0.35, Vector3(0.95, 0.95, 0.95), wtint * 0.82, {"ink": 0.88, "no_count": true})
	_place("crates_stacked", Vector3(-16.0, 0.0, -7.8), 0.3, Vector3(0.8, 0.8, 0.8), wt, {"ink": 0.86})
	_place("barrel_large", Vector3(16.4, 0.0, -7.9), 0.0, Vector3(0.88, 0.88, 0.88), wt, {"ink": 0.86})
	# 巨门正前方暗红地毯上再压一条金色门槛，强调王座入口
	_box(Vector3(3.4, 0.12, 0.22), Vector3(0.0, 0.08, -6.34), gold * 0.72, null, Vector3.ZERO, {"ink": 0.5, "no_shadow": true})


## 房间补光：让整个可玩区都亮起来（主光 Sun 在 main.gd 里，这里只补顶部漫射暖光）
func _set_room_lighting() -> void:
	var col: Color = _theme["light"]
	var e: float = 0.42
	var rng: float = 13.0
	match room_type:
		"boss":
			e = 0.52; rng = 14.0
		"treasure":
			e = 0.46
		"shop":
			e = 0.62
	var fill: Color = col.lerp(Color(0.92, 0.93, 1.0), 0.5)
	_add_light(Vector3(-8.5, 6.0, 1.5), fill, e, rng, false, 0.0)
	_add_light(Vector3(8.5, 6.0, 1.5), fill, e, rng, false, 0.0)