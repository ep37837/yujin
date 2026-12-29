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
	_has_north = has_north
	_doors = doors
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

	if theme_id == "kingdom":
		# 王国 = 王都：两侧换成两排亮窗民宅 + 远景屋顶 + 角楼（御道大街）
		_build_capital_street()
	else:
		# 回廊两侧的暗色遗迹：把外围纯黑填成「废墟里的通道」，同时把走廊衬得更深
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

	# 壁挂火把：两侧交错，z = -4.6 / 0 / 4.6（王都用街灯代替）
	var torch_z: Array = [-4.6, 0.0, 4.6]
	if theme_id != "kingdom":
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


# ================================================================ 王都（王国大层）：城镇 / 都城构件
# 王国大层 = 王国的都城「王都」：每个房型按城镇来搭——半木构民宅、石板街、街灯、
# 广场喷泉、蓝白/红白条纹市集摊、城墙垛口、王宫圆塔与蓝金皇家旗、节庆彩旗。

var _has_north: bool = false
var _doors: Array = []
var _town_seq: int = 0

const CAPITAL_SLATE := Color(0.15, 0.22, 0.41)      # 王都屋顶：皇家蓝石板瓦
const CAPITAL_TERRA := Color(0.55, 0.25, 0.19)      # 陶红瓦
const CAPITAL_CREAM := Color(0.90, 0.84, 0.72)      # 灰泥墙
const CAPITAL_CREAM2 := Color(0.86, 0.80, 0.68)
const CAPITAL_BLUE := Color(0.16, 0.30, 0.62)       # 王都蓝（遮阳篷 / 彩旗 / 旗面）
const CAPITAL_IRON := Color(0.16, 0.17, 0.22)


## 王都民宅：石基座 + 灰泥墙 + 深色木构架 + 暖光窗花箱 + 四坡尖顶 + 烟囱。rot_y=0 时正门朝 +Z。
func _town_house(x: float, z: float, rot_y: float, w: float, h: float, d: float, roof_col: Color, wall_col: Color = CAPITAL_CREAM, opts: Dictionary = {}) -> Node3D:
	var house := Node3D.new()
	_town_seq += 1
	house.name = "TownHouse_%d" % _town_seq
	house.position = Vector3(x, 0.0, z)
	house.rotation.y = rot_y
	_root.add_child(house)
	prop_count += 1
	var timber: Color = Color(0.24, 0.15, 0.10)
	var stone: Color = _tint(_theme["stone"]) * Color(0.74, 0.72, 0.78)
	var top_y: float = 0.5 + h
	var roof_h: float = float(opts.get("roof_h", maxf(1.15, minf(w, d) * 0.52)))
	# 石基座 + 灰泥墙
	_box(Vector3(w + 0.22, 0.5, d + 0.22), Vector3(0.0, 0.25, 0.0), stone, house, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(w, h, d), Vector3(0.0, 0.5 + h * 0.5, 0.0), wall_col, house, Vector3.ZERO, {"ink": 0.8})
	# 深色木构架：四角立柱、上下横梁、侧墙腰梁、正面斜撑
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.16, h, 0.16), Vector3(sx * w * 0.5, 0.5 + h * 0.5, sz * d * 0.5), timber, house, Vector3.ZERO, {"ink": 0.84})
	for yy in [0.57, top_y - 0.09]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(w + 0.08, 0.16, 0.12), Vector3(0.0, yy, sz * (d * 0.5 + 0.02)), timber, house, Vector3.ZERO, {"ink": 0.84})
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.12, 0.16, d + 0.08), Vector3(sx * (w * 0.5 + 0.02), yy, 0.0), timber, house, Vector3.ZERO, {"ink": 0.84})
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.12, 0.14, d + 0.08), Vector3(sx * (w * 0.5 + 0.02), 0.5 + h * 0.52, 0.0), timber, house, Vector3.ZERO, {"ink": 0.84})
		var brace: MeshInstance3D = _box(Vector3(0.13, h * 0.8, 0.1), Vector3(sx * w * 0.24, 0.5 + h * 0.5, d * 0.5 + 0.04), timber, house, Vector3.ZERO, {"ink": 0.84})
		brace.rotation.z = -sx * deg_to_rad(22.0)
	# 前门：深木门 + 门楣 + 金门把
	_box(Vector3(0.64, 1.08, 0.1), Vector3(0.0, 1.04, d * 0.5 + 0.05), Color(0.22, 0.13, 0.08), house, Vector3.ZERO, {"ink": 0.86})
	_box(Vector3(0.88, 0.14, 0.14), Vector3(0.0, 1.65, d * 0.5 + 0.04), timber, house, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.09, 0.09, 0.06), Vector3(0.19, 1.02, d * 0.5 + 0.11), _theme["gold"], house, Vector3.ZERO, {"ink": 0.4})
	# 正面的两扇暖光窗 + 花箱
	if w >= 2.8:
		for sx in [-1.0, 1.0]:
			var wx: float = sx * w * 0.30
			var wy: float = 0.5 + h * 0.58
			_box(Vector3(0.52, 0.56, 0.08), Vector3(wx, wy, d * 0.5 + 0.05), Color(0.16, 0.11, 0.09), house, Vector3.ZERO, {"ink": 0.82})
			_box(Vector3(0.38, 0.42, 0.05), Vector3(wx, wy, d * 0.5 + 0.085), Color(1.0, 0.80, 0.42), house, Vector3.ZERO, {"ink": 0.3, "glow": 1.15, "glow_color": Color(1.0, 0.70, 0.30)})
			_box(Vector3(0.56, 0.14, 0.16), Vector3(wx, wy - 0.37, d * 0.5 + 0.12), Color(0.22, 0.44, 0.28), house, Vector3.ZERO, {"ink": 0.75})
			_box(Vector3(0.12, 0.12, 0.12), Vector3(wx - 0.14, wy - 0.27, d * 0.5 + 0.14), Color(0.86, 0.24, 0.22), house, Vector3.ZERO, {"ink": 0.6})
			_box(Vector3(0.12, 0.12, 0.12), Vector3(wx + 0.12, wy - 0.27, d * 0.5 + 0.14), Color(0.94, 0.76, 0.28), house, Vector3.ZERO, {"ink": 0.6})
	# 两侧墙的暖光窗（回廊两侧的屋子转 90° 后，镜头主要看到山墙这一面）
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var swx: float = sx * (w * 0.5 + 0.05)
			var swz: float = sz * d * 0.20
			var swy: float = 0.5 + h * 0.58
			_box(Vector3(0.08, 0.52, 0.48), Vector3(swx, swy, swz), Color(0.16, 0.11, 0.09), house, Vector3.ZERO, {"ink": 0.82})
			_box(Vector3(0.05, 0.38, 0.34), Vector3(swx + sx * 0.035, swy, swz), Color(1.0, 0.80, 0.42), house, Vector3.ZERO, {"ink": 0.3, "glow": 1.1, "glow_color": Color(1.0, 0.70, 0.30)})
	# 四坡尖顶：4 边锥体（子节点旋 45° → 父节点按 w/d 拉伸，底面正好盖住矩形屋檐）
	var roof_scale := Node3D.new()
	roof_scale.position = Vector3(0.0, top_y + roof_h * 0.5 - 0.06, 0.0)
	roof_scale.scale = Vector3((w + 1.0) * 0.5 / 0.70710678, 1.0, (d + 1.0) * 0.5 / 0.70710678)
	house.add_child(roof_scale)
	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.0
	rm.bottom_radius = 1.0
	rm.height = roof_h
	rm.radial_segments = 4
	rm.rings = 1
	roof.mesh = rm
	roof.material_override = _flat_mat(roof_col, {"ink": 0.85, "shade": 0.56})
	roof.rotation.y = PI * 0.25
	roof_scale.add_child(roof)
	# 屋檐压边（深木色一圈，把屋顶和墙身收口）
	_box(Vector3(w + 1.04, 0.16, d + 1.04), Vector3(0.0, top_y - 0.02, 0.0), timber, house, Vector3.ZERO, {"ink": 0.84})
	# 烟囱
	if not opts.get("no_chimney", false):
		_box(Vector3(0.36, roof_h * 1.05, 0.36), Vector3(w * 0.24, top_y + roof_h * 0.42, -d * 0.16), stone, house, Vector3.ZERO, {"ink": 0.84})
		_box(Vector3(0.46, 0.12, 0.46), Vector3(w * 0.24, top_y + roof_h * 0.42 + roof_h * 0.52, -d * 0.16), Color(0.78, 0.52, 0.36), house, Vector3.ZERO, {"ink": 0.8})
	if opts.get("obstacle", false):
		_add_obstacle(x, z, maxf(w, d) * 0.55)
	return house


## 王都城楼 / 尖塔：圆塔 + 金箍 + 城垛齿 + 锥顶 + 金顶珠 + 箭窗与暖光窗。y 默认 0。
func _town_tower(x: float, z: float, radius: float, h: float, roof_h: float, roof_col: Color = CAPITAL_SLATE, opts: Dictionary = {}) -> Node3D:
	var tw := Node3D.new()
	_town_seq += 1
	tw.name = "TownTower_%d" % _town_seq
	tw.position = Vector3(x, float(opts.get("y", 0.0)), z)
	_root.add_child(tw)
	prop_count += 1
	var tone: Color = opts.get("tone", Color(0.92, 0.92, 0.96))
	var stone: Color = _tint(_theme["stone"]).lerp(Color(0.42, 0.40, 0.42), 0.6) * tone * 0.68
	var gold: Color = _theme["gold"]
	# 塔身
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.94
	cm.bottom_radius = radius * 1.06
	cm.height = h
	cm.radial_segments = 14
	cm.rings = 1
	body.mesh = cm
	body.material_override = _flat_mat(stone, {"ink": 0.86})
	body.position = Vector3(0.0, h * 0.5, 0.0)
	tw.add_child(body)
	# 砌石腰线（两道暗色石箍，让塔身有砖石分层）
	for by in [h * 0.30, h * 0.62]:
		var belt := MeshInstance3D.new()
		var blm := CylinderMesh.new()
		blm.top_radius = radius * 1.0
		blm.bottom_radius = radius * 1.03
		blm.height = 0.14
		blm.radial_segments = 14
		blm.rings = 1
		belt.mesh = blm
		belt.material_override = _flat_mat(stone * 0.62, {"ink": 0.86})
		belt.position = Vector3(0.0, by, 0.0)
		tw.add_child(belt)
	# 塔顶金箍
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = radius * 1.02
	bm.bottom_radius = radius * 1.08
	bm.height = 0.24
	bm.radial_segments = 14
	bm.rings = 1
	band.mesh = bm
	band.material_override = _flat_mat(gold * 0.84, {"ink": 0.62})
	band.position = Vector3(0.0, h - 0.12, 0.0)
	tw.add_child(band)
	# 城垛齿（一圈小方块）
	for i in 8:
		var ang: float = TAU * float(i) / 8.0
		var mb: MeshInstance3D = _box(Vector3(radius * 0.42, 0.42, radius * 0.3), Vector3(cos(ang) * radius * 0.96, h + 0.18, sin(ang) * radius * 0.96), stone, tw, Vector3.ZERO, {"ink": 0.84})
		mb.rotation.y = -ang - PI * 0.5
	# 锥顶 + 金顶珠
	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.0
	rm.bottom_radius = radius * 1.16
	rm.height = roof_h
	rm.radial_segments = 12
	rm.rings = 1
	roof.mesh = rm
	roof.material_override = _flat_mat(roof_col, {"ink": 0.85, "shade": 0.56})
	roof.position = Vector3(0.0, h + 0.36 + roof_h * 0.5, 0.0)
	tw.add_child(roof)
	var fin := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = radius * 0.13
	fm.height = radius * 0.26
	fm.radial_segments = 8
	fm.rings = 4
	fin.mesh = fm
	fin.material_override = _flat_mat(gold, {"ink": 0.42, "glow": 0.6, "glow_color": gold})
	fin.position = Vector3(0.0, h + 0.36 + roof_h + radius * 0.06, 0.0)
	tw.add_child(fin)
	# 正面箭窗 + 暖光窗
	_box(Vector3(0.24, 0.62, 0.12), Vector3(0.0, h * 0.52, radius * 0.97), Color(0.10, 0.09, 0.12), tw, Vector3.ZERO, {"ink": 0.7})
	_box(Vector3(0.3, 0.44, 0.12), Vector3(0.0, h * 0.74, radius * 0.93), Color(1.0, 0.80, 0.42), tw, Vector3.ZERO, {"ink": 0.3, "glow": 1.0, "glow_color": Color(1.0, 0.70, 0.30)})
	return tw


## 王都街灯：石墩 + 铁柱 + 横臂吊灯笼（发光玻璃 + 光晕 + 暖光 OmniLight）。yaw=0 灯臂朝 +X。
func _town_lamp(x: float, z: float, yaw: float = 0.0, energy: float = 1.25, range_m: float = 6.8, block: bool = false) -> Node3D:
	var lamp := Node3D.new()
	_town_seq += 1
	lamp.name = "TownLamp_%d" % _town_seq
	lamp.position = Vector3(x, 0.0, z)
	lamp.rotation.y = yaw
	_root.add_child(lamp)
	prop_count += 1
	var gold: Color = _theme["gold"]
	_box(Vector3(0.46, 0.24, 0.46), Vector3(0.0, 0.12, 0.0), _tint(_theme["stone"]) * Color(0.72, 0.72, 0.8), lamp, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.14, 2.05, 0.14), Vector3(0.0, 1.22, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(0.78, 0.1, 0.1), Vector3(0.26, 2.24, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(0.08, 0.26, 0.08), Vector3(0.6, 2.1, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.8})
	_box(Vector3(0.34, 0.42, 0.34), Vector3(0.6, 1.76, 0.0), Color(1.0, 0.82, 0.46), lamp, Vector3.ZERO, {"ink": 0.5, "glow": 2.0, "glow_color": Color(1.0, 0.72, 0.30)})
	_box(Vector3(0.44, 0.12, 0.44), Vector3(0.6, 2.02, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(0.4, 0.08, 0.4), Vector3(0.6, 1.52, 0.0), gold * 0.82, lamp, Vector3.ZERO, {"ink": 0.6})
	_box(Vector3(0.06, 0.3, 0.06), Vector3(0.0, 2.4, 0.0), gold * 0.82, lamp, Vector3.ZERO, {"ink": 0.6})
	_glow_quad(Vector3(0.6, 1.78, 0.0), Color(1.0, 0.80, 0.46), 1.3, lamp)
	_add_light(Vector3(0.6, 1.8, 0.0), Color(1.0, 0.86, 0.62), energy, range_m, true, 0.0, lamp)
	if block:
		_add_obstacle(x, z, 0.5)
	return lamp


## 王都广场喷泉：石盆 + 亮蓝水面 + 中央石柱水盘 + 发光水柱 + 冷光。占位圆障碍自动登记。
func _town_fountain(x: float, z: float, r: float = 1.45) -> void:
	var stone: Color = _tint(_theme["stone"]).lerp(Color(0.46, 0.44, 0.44), 0.5) * Color(0.68, 0.66, 0.64)
	var stone_hi: Color = stone * 1.08
	var water: Color = Color(0.22, 0.46, 0.74)
	var fn := Node3D.new()
	_town_seq += 1
	fn.name = "TownFountain_%d" % _town_seq
	fn.position = Vector3(x, 0.0, z)
	_root.add_child(fn)
	prop_count += 1
	# 外池：盆体 + 沿口
	var basin := MeshInstance3D.new()
	var bsm := CylinderMesh.new()
	bsm.top_radius = r * 1.04
	bsm.bottom_radius = r * 1.1
	bsm.height = 0.56
	bsm.radial_segments = 24
	bsm.rings = 1
	basin.mesh = bsm
	basin.material_override = _flat_mat(stone, {"ink": 0.84})
	basin.position = Vector3(0.0, 0.28, 0.0)
	fn.add_child(basin)
	var rim := MeshInstance3D.new()
	var rmm := CylinderMesh.new()
	rmm.top_radius = r * 0.98
	rmm.bottom_radius = r * 1.02
	rmm.height = 0.14
	rmm.radial_segments = 24
	rmm.rings = 1
	rim.mesh = rmm
	rim.material_override = _flat_mat(stone_hi, {"ink": 0.8})
	rim.position = Vector3(0.0, 0.6, 0.0)
	fn.add_child(rim)
	# 水面
	var wtr := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = r * 0.84
	wm.bottom_radius = r * 0.84
	wm.height = 0.06
	wm.radial_segments = 24
	wm.rings = 1
	wtr.mesh = wm
	wtr.material_override = _flat_mat(water, {"ink": 0.42, "glow": 0.12, "glow_color": Color(0.36, 0.66, 1.0)})
	wtr.position = Vector3(0.0, 0.57, 0.0)
	fn.add_child(wtr)
	# 中央石柱 + 上层水盘
	var post := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.26
	pm.bottom_radius = 0.4
	pm.height = 1.2
	pm.radial_segments = 12
	pm.rings = 1
	post.mesh = pm
	post.material_override = _flat_mat(stone, {"ink": 0.84})
	post.position = Vector3(0.0, 0.86, 0.0)
	fn.add_child(post)
	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.62
	bm.bottom_radius = 0.24
	bm.height = 0.28
	bm.radial_segments = 16
	bm.rings = 1
	bowl.mesh = bm
	bowl.material_override = _flat_mat(stone_hi, {"ink": 0.8})
	bowl.position = Vector3(0.0, 1.38, 0.0)
	fn.add_child(bowl)
	var bw := MeshInstance3D.new()
	var bwm := CylinderMesh.new()
	bwm.top_radius = 0.52
	bwm.bottom_radius = 0.52
	bwm.height = 0.05
	bwm.radial_segments = 16
	bwm.rings = 1
	bw.mesh = bwm
	bw.material_override = _flat_mat(water, {"ink": 0.35, "glow": 0.16, "glow_color": Color(0.42, 0.72, 1.0)})
	bw.position = Vector3(0.0, 1.54, 0.0)
	fn.add_child(bw)
	# 喷泉水柱
	var jet := MeshInstance3D.new()
	var jm := CylinderMesh.new()
	jm.top_radius = 0.025
	jm.bottom_radius = 0.11
	jm.height = 0.8
	jm.radial_segments = 8
	jm.rings = 1
	jet.mesh = jm
	jet.material_override = _flat_mat(Color(0.62, 0.82, 0.98), {"ink": 0.3, "glow": 0.7, "glow_color": Color(0.52, 0.78, 1.0)})
	jet.position = Vector3(0.0, 1.92, 0.0)
	fn.add_child(jet)
	_add_light(Vector3(0.0, 2.6, 0.0), Color(0.58, 0.80, 1.0), 0.55, 6.0, true, 1.0, fn)
	_add_obstacle(x, z, r + 0.45)


## 王都市集小摊：四柱 + 柜台台布 + 条斑遮阳篷 + 货品（面包 / 苹果 / 酒瓶）+ 可选小招牌（正门朝 +Z）
func _town_booth(x: float, z: float, rot_y: float, w: float = 2.8, d: float = 1.5, accent: Color = CAPITAL_BLUE, cream: Color = Color(0.93, 0.86, 0.68), label: String = "") -> Node3D:
	var booth := Node3D.new()
	_town_seq += 1
	booth.name = "TownBooth_%d" % _town_seq
	booth.position = Vector3(x, 0.0, z)
	booth.rotation.y = rot_y
	_root.add_child(booth)
	prop_count += 1
	var wood: Color = Color(0.42, 0.28, 0.16)
	var wood_dk: Color = Color(0.24, 0.15, 0.09)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.12, 2.3, 0.12), Vector3(sx * (w * 0.5 - 0.08), 1.15, sz * (d * 0.5 - 0.06)), wood_dk, booth, Vector3.ZERO, {"ink": 0.82})
	# 柜台 + 台布 + 正面垂布
	_box(Vector3(w * 0.9, 0.86, d * 0.52), Vector3(0.0, 0.43, d * 0.10), wood, booth, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(w * 0.94, 0.08, d * 0.58), Vector3(0.0, 0.90, d * 0.10), cream, booth, Vector3.ZERO, {"ink": 0.76})
	_box(Vector3(w * 0.9, 0.46, 0.06), Vector3(0.0, 0.62, d * 0.38), accent, booth, Vector3.ZERO, {"ink": 0.74})
	# 斜顶条纹遮阳篷（6 条，蓝/米白或红/米白相间）+ 篷沿垂边
	var roof_pivot := Node3D.new()
	roof_pivot.position = Vector3(0.0, 2.36, 0.0)
	roof_pivot.rotation.x = deg_to_rad(13.0)
	booth.add_child(roof_pivot)
	for i in 6:
		var strip_col: Color = accent if i % 2 == 0 else cream
		_box(Vector3(w / 6.0 + 0.01, 0.1, d + 0.7), Vector3(-w * 0.5 + (float(i) + 0.5) * w / 6.0, 0.0, 0.05), strip_col, roof_pivot, Vector3.ZERO, {"ink": 0.74})
	for i in 6:
		var val_col: Color = cream if i % 2 == 0 else accent
		_box(Vector3(w / 6.0 - 0.04, 0.26, 0.05), Vector3(-w * 0.5 + (float(i) + 0.5) * w / 6.0, 2.06, d * 0.5 + 0.36), val_col, booth, Vector3.ZERO, {"ink": 0.7})
	# 柜台上的货：面包 / 苹果 / 酒瓶
	for i in 3:
		_box(Vector3(0.34, 0.16, 0.2), Vector3(-w * 0.30 + float(i) * 0.36, 1.02, d * 0.1), Color(0.78, 0.52, 0.26), booth, Vector3.ZERO, {"ink": 0.72})
	for i in 4:
		var acol: Color = Color(0.82, 0.22, 0.18) if i != 1 else Color(0.90, 0.70, 0.24)
		_box(Vector3(0.13, 0.13, 0.13), Vector3(w * 0.10 + float(i % 2) * 0.16, 1.01 + float(int(i / 2.0)) * 0.02, d * 0.06 + float(int(i / 2.0)) * 0.16), acol, booth, Vector3.ZERO, {"ink": 0.7})
	_box(Vector3(0.1, 0.3, 0.1), Vector3(w * 0.33, 1.09, d * 0.12), Color(0.20, 0.44, 0.30), booth, Vector3.ZERO, {"ink": 0.72})
	# 摊位小招牌
	if label != "":
		var lb := Label3D.new()
		lb.name = "BoothLabel"
		lb.text = label
		lb.font = Fx.label_font()
		lb.font_size = 64
		lb.pixel_size = 0.0060
		lb.outline_size = 16
		lb.modulate = Color(1.0, 0.88, 0.52)
		lb.outline_modulate = Color(0.10, 0.07, 0.04)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.position = Vector3(0.0, 2.64, d * 0.42)
		booth.add_child(lb)
	_add_obstacle(x, z, maxf(w, d) * 0.55)
	return booth


## 王都节庆彩旗：横跨街道的一根绳 + 蓝 / 金 / 红 / 米白菱形小旗
func _town_bunting(z: float, y: float = 4.05, width: float = 7.4, accent: Color = CAPITAL_BLUE) -> void:
	var gold: Color = _theme["gold"]
	_box(Vector3(width, 0.05, 0.05), Vector3(0.0, y, z), Color(0.18, 0.14, 0.12), null, Vector3.ZERO, {"ink": 0.7, "no_shadow": true})
	var cols: Array = [accent, gold, _theme["accent"], Color(0.93, 0.86, 0.68)]
	for i in 9:
		var px: float = -width * 0.42 + float(i) * (width * 0.84 / 8.0)
		var c: Color = cols[i % 4]
		var flag: MeshInstance3D = _box(Vector3(0.3, 0.3, 0.05), Vector3(px, y - 0.2, z), c, null, Vector3.ZERO, {"ink": 0.72, "no_shadow": true})
		flag.rotation.z = PI * 0.25


## 王国大层·回廊：王都御道大街——两侧两排半木构民宅（亮窗）、第二排远景屋顶、角楼、8 盏街灯、三串节庆彩旗
func _build_capital_street() -> void:
	var slate: Color = CAPITAL_SLATE
	var terracotta: Color = CAPITAL_TERRA
	var creams: Array = [CAPITAL_CREAM, CAPITAL_CREAM2, Color(0.92, 0.86, 0.74)]
	var heights: Array = [3.2, 3.9, 3.4, 3.7, 3.1]
	var dim_wall: Color = Color(0.55, 0.56, 0.66)
	for side in [-1.0, 1.0]:
		var rot: float = PI * 0.5 * (-side)
		var flip: int = 1 if side > 0.0 else 0
		for i in 5:
			var hz: float = -8.3 + 4.15 * i
			var rc: Color = slate if (i + flip) % 2 == 0 else terracotta
			var cw: Color = creams[(i + flip) % 3]
			_town_house(side * 8.9, hz, rot, 3.9, float(heights[i]), 3.0, rc, cw)
		# 第二排远景屋顶（压暗、加高，给御道拉出都城纵深）
		_town_house(side * 13.6, -6.0, rot, 4.2, 5.2, 3.0, slate * 0.72, dim_wall, {"no_chimney": true})
		_town_house(side * 13.8, 1.0, rot, 4.4, 4.6, 3.0, terracotta * 0.72, dim_wall, {"no_chimney": true})
		_town_house(side * 13.6, 8.0, rot, 4.2, 5.6, 3.0, slate * 0.72, dim_wall, {"no_chimney": true})
		_town_tower(side * 17.6, -2.6, 2.0, 6.2, 2.8, slate * 0.8, {"tone": Color(0.78, 0.8, 0.9)})
		# 街灯（4 盏/侧，与墙边石柱错开）
		for lz in [-6.9, -2.4, 2.4, 6.9]:
			var lyaw: float = 0.0 if side < 0.0 else PI
			_town_lamp(side * 2.95, float(lz), lyaw, 1.1, 6.2)
	# 横跨街道的节庆彩旗
	_town_bunting(-6.6, 4.1, 7.4)
	_town_bunting(0.0, 4.1, 7.4)
	_town_bunting(6.6, 4.1, 7.4)


## 王国大层·战斗房：王都街区广场——北墙前一排王都民宅（蓝顶/陶红顶错开）、尖塔天际线、广场喷泉、街灯、前景市集摊
func _dress_capital_battle() -> void:
	var slate: Color = CAPITAL_SLATE
	var terracotta: Color = CAPITAL_TERRA
	_town_house(-13.6, -8.35, 0.0, 4.6, 3.0, 2.2, slate, CAPITAL_CREAM, {"obstacle": true})
	_town_house(-8.5, -8.40, 0.0, 4.0, 3.35, 2.1, terracotta, CAPITAL_CREAM2, {"obstacle": true})
	_town_house(8.5, -8.40, 0.0, 4.0, 3.05, 2.1, slate, CAPITAL_CREAM, {"obstacle": true})
	_town_house(13.6, -8.35, 0.0, 4.6, 3.45, 2.2, terracotta, CAPITAL_CREAM2, {"obstacle": true})
	# 广场喷泉（北门开着时让出门洞通道）
	if not _has_north:
		_town_fountain(0.0, -7.1, 1.4)
	# 街灯
	_town_lamp(-11.6, 1.4, 0.0, 1.25, 6.8, true)
	_town_lamp(11.6, 1.4, PI, 1.25, 6.8, true)
	_town_lamp(-6.9, 3.0, 0.0, 1.15, 6.2, true)
	_town_lamp(6.9, 3.0, PI, 1.15, 6.2, true)
	# 前景市集摊（替代瓦砾）
	_town_booth(-12.4, 5.8, 0.14, 2.8, 1.5, CAPITAL_BLUE, Color(0.93, 0.86, 0.68), "面 包 房")
	_town_booth(12.4, 5.8, -0.14, 2.8, 1.5, CAPITAL_TERRA, Color(0.93, 0.86, 0.68), "花 果 摊")


## 王国大层·宝箱房：王都金库大厅——皇家蓝金旗、尖塔天际线、礼毯两侧街灯、前景特产/杂货小摊
func _dress_capital_treasure() -> void:
	var btone: Color = Color(0.86, 0.80, 0.82)
	_place("banner_blue", Vector3(-4.0, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.05, 1.05, 1.0), btone, {"ink": 0.85, "no_count": true})
	_place("banner_blue", Vector3(4.0, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.05, 1.05, 1.0), btone, {"ink": 0.85, "no_count": true})
	_town_lamp(-4.3, 2.2, 0.0, 1.15, 6.2, true)
	_town_lamp(4.3, 2.2, PI, 1.15, 6.2, true)
	_town_booth(-12.6, 5.6, 0.15, 2.8, 1.4, CAPITAL_BLUE, Color(0.93, 0.86, 0.68), "特 产 店")
	_town_booth(12.6, 5.6, -0.15, 2.8, 1.4, CAPITAL_TERRA, Color(0.93, 0.86, 0.68), "杂 货 铺")


## 王国大层·商店房：王都集市广场——「王都集市」主摊 + 蓝白面包坊 / 红白水果摊 + 4 盏街灯 + 尖塔天际线
func _dress_capital_shop() -> void:
	var cream: Color = Color(0.93, 0.86, 0.68)
	_town_booth(-12.9, -4.5, 0.12, 2.8, 1.5, CAPITAL_BLUE, cream, "面 包 坊")
	_town_booth(12.0, 5.7, -0.14, 2.8, 1.5, CAPITAL_TERRA, cream, "水 果 摊")
	_town_lamp(-9.8, 5.4, 0.0, 1.2, 6.5, true)
	_town_lamp(8.4, 5.8, PI, 1.15, 6.2, true)
	_town_lamp(-4.4, 3.6, 0.0, 1.1, 6.0, true)
	_town_lamp(4.4, 3.6, PI, 1.1, 6.0, true)


## 王国大层·BOSS 房：王宫大门——巨门两侧四座圆塔（金箍城垛蓝锥顶）、北墙城垛、街灯、前景王都特产 / 兵器铺
func _dress_capital_boss() -> void:
	var slate: Color = CAPITAL_SLATE
	var stone: Color = _tint(_theme["stone"]) * 0.92
	# 王宫大门两侧圆塔（贴近镜头的两座大塔 + 外侧两座小塔）
	_town_tower(-10.7, -8.4, 1.85, 3.75, 1.85, slate)
	_town_tower(10.7, -8.4, 1.85, 3.75, 1.85, slate)
	_town_tower(-15.7, -8.9, 1.25, 3.0, 1.45, slate, {"tone": Color(0.86, 0.86, 0.95)})
	_town_tower(15.7, -8.9, 1.25, 3.0, 1.45, slate, {"tone": Color(0.86, 0.86, 0.95)})
	# 北墙顶的城垛（跳过中央巨门与塔楼）
	var wall_top: float = 4.56
	for i in 21:
		var x: float = -16.0 + float(i) * 1.6
		if absf(x) < 3.4:
			continue
		if absf(absf(x) - 10.7) < 2.0 or absf(absf(x) - 15.7) < 1.4:
			continue
		_box(Vector3(0.95, 0.62, 0.66), Vector3(x, wall_top + 0.24, WALL_NZ), stone, null, Vector3.ZERO, {"ink": 0.86})
	# 王宫门前街灯
	_town_lamp(-5.8, 1.4, 0.0, 1.25, 6.8, true)
	_town_lamp(5.8, 1.4, PI, 1.25, 6.8, true)
	_town_lamp(-9.6, 5.2, 0.0, 1.15, 6.2, true)
	_town_lamp(9.6, 5.2, PI, 1.15, 6.2, true)
	# 前景两侧市集摊
	_town_booth(-12.9, 6.0, 0.18, 2.8, 1.4, CAPITAL_BLUE, Color(0.93, 0.86, 0.68), "王 都 特 产")
	_town_booth(12.9, 6.0, -0.18, 2.8, 1.4, CAPITAL_TERRA, Color(0.93, 0.86, 0.68), "兵 器 铺")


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
	if room_type == "shop" and theme_id != "kingdom":
		base_model = "floor_wood_large"
		ftint = Color(0.56, 0.64, 0.72)
	elif room_type == "shop":
		# 王国 = 王都集市广场：露天石板地
		ftint = _tint(_theme["floor"]) * Color(1.08, 1.04, 0.98)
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
			_place(model, Vector3(x, 0.0, WALL_NZ + z_off), 0.0, sc, wtint * (0.84 if theme_id == "kingdom" else 1.42), {"ink": 0.9, "no_count": true})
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

	if theme_id == "kingdom":
		# 王国 = 王都：北墙前民宅 + 尖塔 + 广场喷泉 + 街灯 + 市集摊
		_dress_capital_battle()
	else:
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
	if theme_id == "kingdom":
		_dress_capital_treasure()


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
	sign_lb.text = "王 都 集 市" if theme_id == "kingdom" else "杂 货 铺"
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
	if theme_id == "kingdom":
		_dress_capital_shop()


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
	var boss_bn: String = "banner_blue" if theme_id == "kingdom" else "banner_red"
	for bx in [-5.9, 5.9]:
		_place(boss_bn, Vector3(bx, 0.68, WALL_NZ + 0.52), 0.0, Vector3(1.35, 1.35, 1.0), btone3, {"ink": 0.85, "no_count": true})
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
	if theme_id != "kingdom":
		_place("rubble_half", Vector3(-16.2, 0.0, 7.0), 0.35, Vector3(0.95, 0.95, 0.95), wtint * 0.82, {"ink": 0.88, "no_count": true})
		_place("rubble_half", Vector3(16.2, 0.0, 7.0), -0.35, Vector3(0.95, 0.95, 0.95), wtint * 0.82, {"ink": 0.88, "no_count": true})
	_place("crates_stacked", Vector3(-16.0, 0.0, -7.8), 0.3, Vector3(0.8, 0.8, 0.8), wt, {"ink": 0.86})
	_place("barrel_large", Vector3(16.4, 0.0, -7.9), 0.0, Vector3(0.88, 0.88, 0.88), wt, {"ink": 0.86})
	# 巨门正前方暗红地毯上再压一条金色门槛，强调王座入口
	_box(Vector3(3.4, 0.12, 0.22), Vector3(0.0, 0.08, -6.34), gold * 0.72, null, Vector3.ZERO, {"ink": 0.5, "no_shadow": true})
	if theme_id == "kingdom":
		_dress_capital_boss()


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