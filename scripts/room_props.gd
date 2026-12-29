extends Node3D
## 局内真 3D 房间布景（RoomDiorama）
## 用 KayKit Dungeon Remastered（CC0）的模块化地牢件，按「大层主题 + 房型」拼出完整 3D 房间：
##   地板（大块地砖 + 中央 2m 小砖拼花 / 木地板）、北墙 + 东西墙（带真实门洞）、柱廊、壁挂火把、
##   火盆、旗帜、宝箱高台、带顶棚的商店摊位、BOSS 巨门 + 阶梯等。
## 所有构件走 ModelStyle 统一手绘墨线 + 两阶赛璐璐 shader；火把带真实 OmniLight + 加色光晕。
## 对外仍保留旧 RoomProps 的接口：apply / clear_props / obstacle_points / main_building / feature。

const KK_DIR := "res://assets/models/kk/dungeon/"
const GLOW_TEX := preload("res://assets/sprites/soft_glow.png")
const PAVING_SHADER := preload("res://assets/shaders/paving.gdshader")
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

	# 地板：整块程序化手绘石板（世界坐标 Voronoi 石板 + 墨线石缝，任意距离都锐利）
	var base_model := "floor_tile_large"
	if theme_id == "elf":
		base_model = "floor_dirt_large"
	_paving_plane(Vector2(8.5, 20.6), Vector3(0.0, 0.0, 0.0), _paving_base_col(), _paving_theme_opts(0.88))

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
	if theme_id == "kingdom":
		carpet = Color(0.36, 0.09, 0.09)   # 王都御道：褪色暗绯红旧呢毯，别太鲜亮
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
		"shade_floor": float(opts.get("shade", 0.66)),
		"shade_tint": opts.get("shade_tint", Color(0.66, 0.70, 0.88)),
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


func _cylinder_p(rt: float, rb: float, h: float, pos: Vector3, col: Color, parent: Node3D = null, rot: Vector3 = Vector3.ZERO, opts: Dictionary = {}, segs: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = _flat_mat(col, opts)
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if opts.get("no_shadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else _root).add_child(mi)
	return mi


## 两点之间的圆台肢体（雕像四肢 / 斜柱用）：a→b，r1 为 b 端半径，r2 为 a 端半径
func _limb_p(a: Vector3, b: Vector3, r1: float, r2: float, col: Color, parent: Node3D, opts: Dictionary = {}, segs: int = 10) -> MeshInstance3D:
	var d: Vector3 = b - a
	var h: float = maxf(d.length(), 0.001)
	var mi: MeshInstance3D = _cylinder_p(r1, r2, h, (a + b) * 0.5, col, parent, Vector3.ZERO, opts, segs)
	mi.quaternion = Quaternion(Vector3.UP, d.normalized())
	return mi


func _sphere_p(scl: Vector3, pos: Vector3, col: Color, parent: Node3D = null, rot: Vector3 = Vector3.ZERO, opts: Dictionary = {}, segs: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = segs
	sm.rings = maxi(segs / 2, 4)
	mi.mesh = sm
	mi.material_override = _flat_mat(col, opts)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if opts.get("no_shadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else _root).add_child(mi)
	return mi


## 圆锥几何体（王冠齿 / 剑尖 / 装饰尖顶用）
func _cone_p(radius: float, height: float, pos: Vector3, col: Color, parent: Node3D = null, rot: Vector3 = Vector3.ZERO, opts: Dictionary = {}, segs: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = _flat_mat(col, opts)
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if opts.get("no_shadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else _root).add_child(mi)
	return mi


func _torus_p(inner: float, outer: float, pos: Vector3, col: Color, parent: Node3D = null, rot: Vector3 = Vector3.ZERO, opts: Dictionary = {}, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 14
	tm.ring_segments = 6
	mi.mesh = tm
	mi.material_override = _flat_mat(col, opts)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if opts.get("no_shadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(parent if parent != null else _root).add_child(mi)
	return mi


## 小三角旗（彩旗用）：中间略折的布片
func _tri_pennant(width: float, height: float, col: Color, pos: Vector3, parent: Node3D = null, yaw: float = 0.0, opts: Dictionary = {}) -> MeshInstance3D:
	var w2: float = width * 0.5
	var verts := PackedVector3Array([
		Vector3(-w2, 0.0, 0.0), Vector3(0.0, 0.0, 0.035), Vector3(w2, 0.0, 0.0),
		Vector3(0.0, -height, 0.045),
	])
	var normals := PackedVector3Array([Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1)])
	var idx := PackedInt32Array([0, 1, 3, 1, 2, 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _flat_mat(col, opts)
	mi.position = pos
	mi.rotation.y = yaw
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


# ================================================================ 王国大层·王都（中世纪城镇）
# 王国 = 王国的都城「王都」，按中世纪城镇来搭：半木构土墙民宅（茅草 / 旧木瓦 / 旧石板屋顶）、
# 石砌水井、木柱挂灯（铁笼油灯）、原木架 + 亚麻布棚的市集摊、石砌城楼圆塔（城垛 + 旧瓦锥顶）、
# 褪色呢布节庆彩旗。不用现代街灯、喷泉、亮色条纹遮阳篷和悬浮字小招牌。

var _has_north: bool = false
var _doors: Array = []
var _town_seq: int = 0

const CAPITAL_THATCH := Color(0.50, 0.41, 0.25)     # 茅草顶
const CAPITAL_SHINGLE := Color(0.29, 0.21, 0.15)    # 旧木瓦顶
const CAPITAL_SLATE := Color(0.24, 0.26, 0.29)      # 旧石板瓦顶（灰暗）
const CAPITAL_TERRA := Color(0.41, 0.24, 0.17)      # 旧陶土瓦
const CAPITAL_CREAM := Color(0.71, 0.63, 0.49)      # 旧灰泥墙（压暗去艳）
const CAPITAL_CREAM2 := Color(0.64, 0.56, 0.43)     # 更深泥墙
const CAPITAL_CREAM3 := Color(0.75, 0.69, 0.57)     # 略浅灰泥
const CAPITAL_TIMBER := Color(0.20, 0.13, 0.08)     # 深色老木梁
const CAPITAL_WOOD := Color(0.35, 0.24, 0.15)       # 原木
const CAPITAL_WOOD_DK := Color(0.23, 0.15, 0.09)    # 老木
const CAPITAL_IRON := Color(0.13, 0.13, 0.15)       # 熟铁
const CAPITAL_LINEN := Color(0.70, 0.62, 0.47)      # 原色亚麻布
const CAPITAL_OCHRE := Color(0.60, 0.45, 0.24)      # 赭黄布
const CAPITAL_WINE := Color(0.38, 0.16, 0.13)       # 酒红呢布
const CAPITAL_INDIGO := Color(0.19, 0.24, 0.34)     # 褪色靛蓝布


## 中世纪王都民宅：石基座 + 土黄灰泥墙 + 深色木构架 + 木门铁环 + 暖光窗 / 木窗板 / 花箱 + 四坡尖顶（顶面叠 3 层瓦/草檐）+ 石烟囱。rot_y=0 时正门朝 +Z。
func _town_house(x: float, z: float, rot_y: float, w: float, h: float, d: float, roof_col: Color, wall_col: Color = CAPITAL_CREAM, opts: Dictionary = {}) -> Node3D:
	var house := Node3D.new()
	_town_seq += 1
	house.name = "TownHouse_%d" % _town_seq
	house.position = Vector3(x, 0.0, z)
	house.rotation.y = rot_y
	_root.add_child(house)
	prop_count += 1
	var timber: Color = CAPITAL_TIMBER
	var stone: Color = _tint(_theme["stone"]).lerp(Color(0.34, 0.32, 0.31), 0.65) * 0.78
	var top_y: float = 0.55 + h
	var roof_h: float = float(opts.get("roof_h", maxf(1.15, minf(w, d) * 0.52)))
	# 石基座 + 灰泥墙
	_box(Vector3(w + 0.24, 0.55, d + 0.24), Vector3(0.0, 0.275, 0.0), stone, house, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(w, h, d), Vector3(0.0, 0.55 + h * 0.5, 0.0), wall_col, house, Vector3.ZERO, {"ink": 0.8})
	# 深色木构架：四角立柱、上下横梁、侧墙腰梁、正面斜撑
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.18, h, 0.18), Vector3(sx * w * 0.5, 0.55 + h * 0.5, sz * d * 0.5), timber, house, Vector3.ZERO, {"ink": 0.84})
	# 正面两根竖向木骨（门与窗之间），把大片灰泥墙分成经典半木构格子
	if w >= 2.8:
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.13, h, 0.1), Vector3(sx * w * 0.14, 0.55 + h * 0.5, d * 0.5 + 0.03), timber, house, Vector3.ZERO, {"ink": 0.82})
	for yy in [0.62, top_y - 0.09]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(w + 0.08, 0.17, 0.12), Vector3(0.0, yy, sz * (d * 0.5 + 0.02)), timber, house, Vector3.ZERO, {"ink": 0.84})
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.12, 0.17, d + 0.08), Vector3(sx * (w * 0.5 + 0.02), yy, 0.0), timber, house, Vector3.ZERO, {"ink": 0.84})
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.12, 0.14, d + 0.08), Vector3(sx * (w * 0.5 + 0.02), 0.55 + h * 0.52, 0.0), timber, house, Vector3.ZERO, {"ink": 0.84})
		var brace: MeshInstance3D = _box(Vector3(0.13, h * 0.8, 0.1), Vector3(sx * w * 0.24, 0.55 + h * 0.5, d * 0.5 + 0.04), timber, house, Vector3.ZERO, {"ink": 0.84})
		brace.rotation.z = -sx * deg_to_rad(22.0)
	# 正面窗下腰梁（把上下层木构分开）
	_box(Vector3(w * 0.94, 0.12, 0.1), Vector3(0.0, 0.55 + h * 0.39, d * 0.5 + 0.035), timber, house, Vector3.ZERO, {"ink": 0.84})
	# 石基块：沿正面底脚砌一排深浅不一的条石
	for bi in 4:
		var bx: float = -w * 0.36 + float(bi) * (w * 0.72 / 3.0)
		var bcol: Color = stone * (1.22 if bi % 2 == 0 else 0.82)
		_box(Vector3(w * 0.72 / 3.0 - 0.04, 0.34, 0.09), Vector3(bx, 0.19 + 0.03 * float(bi % 2), d * 0.5 + 0.135), bcol, house, Vector3.ZERO, {"ink": 0.86})
	# 前门：石框 + 竖木板门 + 铁环门把 + 木门楣
	_box(Vector3(0.2, 1.16, 0.16), Vector3(-0.39, 1.08, d * 0.5 + 0.04), stone * 0.9, house, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.2, 1.16, 0.16), Vector3(0.39, 1.08, d * 0.5 + 0.04), stone * 0.9, house, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.64, 1.08, 0.1), Vector3(0.0, 1.04, d * 0.5 + 0.06), Color(0.20, 0.12, 0.075), house, Vector3.ZERO, {"ink": 0.86})
	for dx in [-0.2, 0.0, 0.2]:
		_box(Vector3(0.035, 1.02, 0.03), Vector3(dx, 1.04, d * 0.5 + 0.115), Color(0.13, 0.085, 0.055), house, Vector3.ZERO, {"ink": 0.7})
	_box(Vector3(0.92, 0.15, 0.16), Vector3(0.0, 1.66, d * 0.5 + 0.03), timber, house, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.1, 0.1, 0.05), Vector3(0.17, 1.03, d * 0.5 + 0.125), CAPITAL_IRON, house, Vector3.ZERO, {"ink": 0.54})
	# 门前石阶 + 两条铁铰链带 + 门环
	_box(Vector3(0.86, 0.11, 0.28), Vector3(0.0, 0.055, d * 0.5 + 0.24), stone * 1.16, house, Vector3.ZERO, {"ink": 0.84})
	for hy in [0.72, 1.34]:
		_box(Vector3(0.44, 0.06, 0.035), Vector3(-0.09, hy, d * 0.5 + 0.125), CAPITAL_IRON, house, Vector3.ZERO, {"ink": 0.76})
		_sphere_p(Vector3(0.025, 0.025, 0.02), Vector3(0.10, hy, d * 0.5 + 0.135), CAPITAL_IRON, house, Vector3.ZERO, {"ink": 0.76}, 6)
	_torus_p(0.036, 0.062, Vector3(0.17, 1.01, d * 0.5 + 0.155), CAPITAL_IRON, house, Vector3.ZERO, {"ink": 0.7}, Vector3(1.0, 1.0, 0.5))
	# 正面的两扇暖光窗 + 木窗板 + 木花箱
	if w >= 2.8:
		for sx in [-1.0, 1.0]:
			var wx: float = sx * w * 0.30
			var wy: float = 0.55 + h * 0.58
			_box(Vector3(0.52, 0.56, 0.08), Vector3(wx, wy, d * 0.5 + 0.05), Color(0.15, 0.10, 0.075), house, Vector3.ZERO, {"ink": 0.82})
			_box(Vector3(0.36, 0.40, 0.05), Vector3(wx, wy, d * 0.5 + 0.085), Color(1.0, 0.72, 0.34), house, Vector3.ZERO, {"ink": 0.3, "glow": 0.95, "glow_color": Color(1.0, 0.62, 0.26)})
			for sh in [-1.0, 1.0]:
				_box(Vector3(0.15, 0.46, 0.055), Vector3(wx + sh * 0.335, wy, d * 0.5 + 0.07), CAPITAL_WOOD_DK, house, Vector3.ZERO, {"ink": 0.82})
			# 十字窗棂
			_box(Vector3(0.04, 0.43, 0.035), Vector3(wx, wy, d * 0.5 + 0.112), CAPITAL_WOOD_DK, house, Vector3.ZERO, {"ink": 0.8})
			_box(Vector3(0.39, 0.04, 0.035), Vector3(wx, wy, d * 0.5 + 0.112), CAPITAL_WOOD_DK, house, Vector3.ZERO, {"ink": 0.8})
			_box(Vector3(0.6, 0.15, 0.2), Vector3(wx, wy - 0.37, d * 0.5 + 0.14), CAPITAL_WOOD_DK, house, Vector3.ZERO, {"ink": 0.82})
			_box(Vector3(0.5, 0.11, 0.15), Vector3(wx, wy - 0.30, d * 0.5 + 0.14), Color(0.2, 0.36, 0.2), house, Vector3.ZERO, {"ink": 0.76})
			_box(Vector3(0.1, 0.1, 0.1), Vector3(wx - 0.13, wy - 0.23, d * 0.5 + 0.15), Color(0.74, 0.22, 0.18), house, Vector3.ZERO, {"ink": 0.6})
			_box(Vector3(0.1, 0.1, 0.1), Vector3(wx + 0.11, wy - 0.23, d * 0.5 + 0.15), Color(0.84, 0.66, 0.24), house, Vector3.ZERO, {"ink": 0.6})
			_sphere_p(Vector3(0.055, 0.055, 0.055), Vector3(wx - 0.01, wy - 0.25, d * 0.5 + 0.165), Color(0.78, 0.42, 0.24), house, Vector3.ZERO, {"ink": 0.62}, 6)
			_sphere_p(Vector3(0.05, 0.05, 0.05), Vector3(wx + 0.16, wy - 0.26, d * 0.5 + 0.15), Color(0.86, 0.76, 0.42), house, Vector3.ZERO, {"ink": 0.62}, 6)
	# 两侧山墙的暖光窗（回廊两侧的屋子转 90° 后，镜头主要看到山墙这一面）
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var swx: float = sx * (w * 0.5 + 0.05)
			var swz: float = sz * d * 0.20
			var swy: float = 0.55 + h * 0.58
			_box(Vector3(0.08, 0.52, 0.48), Vector3(swx, swy, swz), Color(0.15, 0.10, 0.075), house, Vector3.ZERO, {"ink": 0.82})
			_box(Vector3(0.05, 0.38, 0.34), Vector3(swx + sx * 0.035, swy, swz), Color(1.0, 0.72, 0.34), house, Vector3.ZERO, {"ink": 0.3, "glow": 0.9, "glow_color": Color(1.0, 0.62, 0.26)})
	# 双坡人字顶：三棱柱 PrismMesh，屋脊沿面宽方向（X），南坡大屋面正对镜头，山墙在左右两端——一眼就是中世纪村镇民宅
	var roof_span: float = d + 0.95
	var roof_len: float = w + 0.06
	var pr := PrismMesh.new()
	pr.size = Vector3(roof_span, roof_h, roof_len)
	pr.left_to_right = 0.5
	var roof := MeshInstance3D.new()
	roof.mesh = pr
	roof.rotation.y = PI * 0.5
	roof.material_override = _flat_mat(roof_col, {"ink": 0.85, "shade": 0.56})
	roof.position = Vector3(0.0, top_y + roof_h * 0.5 - 0.03, 0.0)
	house.add_child(roof)
	# 屋脊压木（沿 X 横贯）
	_box(Vector3(roof_len + 0.04, 0.15, 0.24), Vector3(0.0, top_y + roof_h - 0.05, 0.0), CAPITAL_WOOD_DK, house, Vector3.ZERO, {"ink": 0.84})
	# 左右山墙：灰泥三角填面 + 木构架（底梁 / 中柱 / 人字斜撑），压在三棱柱端面上
	var brace_len: float = sqrt(d * d * 0.055 + roof_h * roof_h * 0.55)
	for sx in [-1.0, 1.0]:
		var gx: float = sx * (w * 0.5 + 0.045)
		var gable := PrismMesh.new()
		gable.size = Vector3(d * 0.99, roof_h * 0.93, 0.09)
		gable.left_to_right = 0.5
		var gm := MeshInstance3D.new()
		gm.mesh = gable
		gm.rotation.y = PI * 0.5
		gm.material_override = _flat_mat(wall_col.darkened(0.04), {"ink": 0.82})
		gm.position = Vector3(gx, top_y + roof_h * 0.45, 0.0)
		house.add_child(gm)
		_box(Vector3(0.08, 0.14, d * 0.96), Vector3(gx + sx * 0.05, top_y + 0.05, 0.0), timber, house, Vector3.ZERO, {"ink": 0.84})
		_box(Vector3(0.08, roof_h * 0.82, 0.13), Vector3(gx + sx * 0.05, top_y + roof_h * 0.45, 0.0), timber, house, Vector3.ZERO, {"ink": 0.84})
		for sz in [-1.0, 1.0]:
			var brace: MeshInstance3D = _box(Vector3(0.075, brace_len, 0.11), Vector3(gx + sx * 0.055, top_y + roof_h * 0.40, sz * d * 0.115), timber, house, Vector3.ZERO, {"ink": 0.84})
			brace.rotation.x = atan2(-sz * d * 0.235, roof_h * 0.74)
	# 屋顶瓦垄/茅草层、封檐板、椽尾、老虎窗
	_add_house_roof_detail(house, top_y, roof_h, w, d, roof_col, stone, wall_col, opts)
	# 屋檐压边（深色老木一圈，把屋顶和墙身收口）
	_box(Vector3(w + 1.04, 0.17, d + 1.04), Vector3(0.0, top_y - 0.02, 0.0), timber, house, Vector3.ZERO, {"ink": 0.84})
	# 石烟囱
	if not opts.get("no_chimney", false):
		_box(Vector3(0.38, roof_h * 1.18, 0.38), Vector3(w * 0.19, top_y + roof_h * 0.56, d * 0.16), stone, house, Vector3.ZERO, {"ink": 0.84})
		_box(Vector3(0.48, 0.13, 0.48), Vector3(w * 0.19, top_y + roof_h * 0.56 + roof_h * 0.59, d * 0.16), Color(0.56, 0.42, 0.32), house, Vector3.ZERO, {"ink": 0.8})
	if opts.get("obstacle", false):
		_add_obstacle(x, z, maxf(w, d) * 0.55)
	return house


## 民宅屋顶细节：双坡屋面叠瓦/茅草层、山墙封檐板、檐口挂板与椽尾、正面老虎窗
func _add_house_roof_detail(house: Node3D, top_y: float, roof_h: float, w: float, d: float, roof_col: Color, stone: Color, wall_col: Color, opts: Dictionary) -> void:
	var roof_span: float = d + 0.95
	var roof_len: float = w + 0.06
	var slope_len: float = sqrt(pow(roof_span * 0.5, 2.0) + roof_h * roof_h)
	var ang: float = atan2(roof_h, roof_span * 0.5)
	var rows: int = int(opts.get("roof_rows", 5))
	for sz in [-1.0, 1.0]:
		for r in rows:
			var f: float = (float(r) + 0.5) / float(rows)
			var strip_col: Color = roof_col.lightened(0.075) if r % 2 == 0 else roof_col.darkened(0.095)
			var strip_len: float = slope_len / float(rows) * 1.10
			var py: float = top_y + roof_h * (1.0 - f) - 0.03 + cos(ang) * 0.048
			var pz: float = sz * (roof_span * 0.5 * f) + sz * sin(ang) * 0.048
			_box(Vector3(roof_len + 0.02, 0.05, strip_len), Vector3(0.0, py, pz), strip_col, house, Vector3(sz * ang, 0.0, 0.0), {"ink": 0.84})
		# 檐口封檐板 + 椽尾
		_box(Vector3(roof_len + 0.08, 0.12, 0.11), Vector3(0.0, top_y - 0.075, sz * (roof_span * 0.5 - 0.02)), CAPITAL_WOOD_DK, house, Vector3.ZERO, {"ink": 0.86})
		if sz > 0.0:
			for rx in [-0.38, -0.19, 0.0, 0.19, 0.38]:
				_box(Vector3(0.10, 0.11, 0.24), Vector3(float(rx) * w, top_y - 0.13, d * 0.5 + 0.32), CAPITAL_WOOD, house, Vector3.ZERO, {"ink": 0.84})
	# 山墙封檐板（沿两边坡顺下来）
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var by: float = top_y + roof_h * 0.5 - 0.03 + cos(ang) * 0.055
			var bz: float = sz * (roof_span * 0.25) + sz * sin(ang) * 0.055
			_box(Vector3(0.12, 0.12, slope_len + 0.08), Vector3(sx * (w * 0.5 + 0.085), by, bz), CAPITAL_WOOD_DK, house, Vector3(sz * ang, 0.0, 0.0), {"ink": 0.86})
	# 正面老虎窗（够宽的屋子才有）
	if w >= 4.15 and roof_h >= 1.25 and opts.get("dormer", true):
		var dx: float = -w * 0.16
		var dz: float = d * 0.135
		var f_dz: float = clampf((dz + 0.06) / (roof_span * 0.5), 0.0, 0.9)
		var sy: float = top_y + roof_h * (1.0 - f_dz) - 0.03
		var dy: float = sy + 0.16
		# 老虎窗墙身 + 正面暖窗
		_box(Vector3(0.66, 0.56, 0.52), Vector3(dx, dy, dz), wall_col.darkened(0.05), house, Vector3.ZERO, {"ink": 0.84})
		for cx in [-1.0, 1.0]:
			_box(Vector3(0.1, 0.58, 0.09), Vector3(dx + cx * 0.30, dy, dz + 0.255), CAPITAL_TIMBER, house, Vector3.ZERO, {"ink": 0.84})
		_box(Vector3(0.44, 0.36, 0.05), Vector3(dx, dy + 0.02, dz + 0.27), Color(0.14, 0.095, 0.07), house, Vector3.ZERO, {"ink": 0.8})
		_box(Vector3(0.30, 0.25, 0.04), Vector3(dx, dy + 0.02, dz + 0.292), Color(1.0, 0.72, 0.34), house, Vector3.ZERO, {"ink": 0.3, "glow": 0.95, "glow_color": Color(1.0, 0.62, 0.26)})
		_box(Vector3(0.035, 0.26, 0.03), Vector3(dx, dy + 0.02, dz + 0.312), CAPITAL_TIMBER, house, Vector3.ZERO, {"ink": 0.8})
		# 老虎窗小双坡顶
		for sx2 in [-1.0, 1.0]:
			_box(Vector3(0.40, 0.055, 0.80), Vector3(dx + sx2 * 0.19, dy + 0.34, dz), roof_col.darkened(0.12), house, Vector3(0.0, 0.0, -sx2 * deg_to_rad(34.0)), {"ink": 0.84})
		_box(Vector3(0.05, 0.07, 0.84), Vector3(dx, dy + 0.46, dz), CAPITAL_WOOD_DK, house, Vector3.ZERO, {"ink": 0.84})


## 中世纪城楼 / 圆塔：粗石塔身 + 两道砌石腰线 + 暗铜箍 + 城垛齿 + 深色旧瓦锥顶 + 暗铜顶珠 + 箭窗 / 暖光窗
func _town_tower(x: float, z: float, radius: float, h: float, roof_h: float, roof_col: Color = CAPITAL_SLATE, opts: Dictionary = {}) -> Node3D:
	var tw := Node3D.new()
	_town_seq += 1
	tw.name = "TownTower_%d" % _town_seq
	tw.position = Vector3(x, float(opts.get("y", 0.0)), z)
	_root.add_child(tw)
	prop_count += 1
	var tone: Color = opts.get("tone", Color(0.92, 0.92, 0.96))
	var stone: Color = _tint(_theme["stone"]).lerp(Color(0.42, 0.40, 0.42), 0.6) * tone * 0.68
	var bronze: Color = _theme["gold"] * 0.62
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
	# 塔顶暗铜箍
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = radius * 1.02
	bm.bottom_radius = radius * 1.08
	bm.height = 0.24
	bm.radial_segments = 14
	bm.rings = 1
	band.mesh = bm
	band.material_override = _flat_mat(bronze, {"ink": 0.66})
	band.position = Vector3(0.0, h - 0.12, 0.0)
	tw.add_child(band)
	# 城垛齿（一圈小方块）
	for i in 8:
		var ang: float = TAU * float(i) / 8.0
		var mb: MeshInstance3D = _box(Vector3(radius * 0.42, 0.42, radius * 0.3), Vector3(cos(ang) * radius * 0.96, h + 0.18, sin(ang) * radius * 0.96), stone, tw, Vector3.ZERO, {"ink": 0.84})
		mb.rotation.y = -ang - PI * 0.5
		var cap: MeshInstance3D = _box(Vector3(radius * 0.48, 0.09, radius * 0.36), Vector3(cos(ang) * radius * 0.96, h + 0.435, sin(ang) * radius * 0.96), stone * 1.18, tw, Vector3.ZERO, {"ink": 0.84})
		cap.rotation.y = -ang - PI * 0.5
	# 锥顶 + 暗铜顶珠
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
	fin.material_override = _flat_mat(bronze, {"ink": 0.55, "glow": 0.25, "glow_color": bronze})
	fin.position = Vector3(0.0, h + 0.36 + roof_h + radius * 0.06, 0.0)
	tw.add_child(fin)
	# 石基座 + 塔脚扶壁
	_cylinder_p(radius * 1.10, radius * 1.19, 0.44, Vector3(0.0, 0.22, 0.0), stone * 0.76, tw, Vector3.ZERO, {"ink": 0.86}, 14)
	for bi in 4:
		var ba: float = PI * 0.25 + PI * 0.5 * float(bi)
		var but: MeshInstance3D = _box(Vector3(radius * 0.34, 1.15, radius * 0.30), Vector3(cos(ba) * radius * 1.04, 0.56, sin(ba) * radius * 1.04), stone * 0.88, tw, Vector3.ZERO, {"ink": 0.86})
		but.rotation.y = PI * 0.5 - ba
		var bcap: MeshInstance3D = _box(Vector3(radius * 0.42, 0.14, radius * 0.38), Vector3(cos(ba) * radius * 1.05, 1.18, sin(ba) * radius * 1.05), stone * 1.12, tw, Vector3.ZERO, {"ink": 0.84})
		bcap.rotation.y = PI * 0.5 - ba
	# 塔身错缝砌石（三圈深浅条石，绕塔身凸出一点）
	for row in 3:
		var fy: float = [0.20, 0.43, 0.66][row]
		var ry: float = h * fy
		var rr: float = radius * (1.06 - 0.12 * fy) + 0.015
		var cnt: int = 9
		for i in cnt:
			var a2: float = TAU * (float(i) + (0.5 if row % 2 == 1 else 0.0)) / float(cnt)
			if abs(sin(a2) - 1.0) < 0.15 or abs(sin(a2) + 1.0) < 0.15:
				continue
			var bcol2: Color = stone * (1.18 if (i + row) % 2 == 0 else 0.80)
			var blk: MeshInstance3D = _box(Vector3(radius * 0.34, 0.21, 0.14), Vector3(cos(a2) * rr, ry + 0.05 * float((i % 3) - 1), sin(a2) * rr), bcol2, tw, Vector3.ZERO, {"ink": 0.86})
			blk.rotation.y = PI * 0.5 - a2
	# 城垛下挑檐石线
	_cylinder_p(radius * 1.03, radius * 0.98, 0.16, Vector3(0.0, h + 0.02, 0.0), stone * 0.82, tw, Vector3.ZERO, {"ink": 0.84}, 14)
	# 塔顶旧木檐口环 + 锥顶叠瓦环（四层瓦圈，深浅相间）
	_cylinder_p(radius * 1.21, radius * 1.23, 0.13, Vector3(0.0, h + 0.365, 0.0), CAPITAL_WOOD_DK, tw, Vector3.ZERO, {"ink": 0.86}, 12)
	for ti in 4:
		var tf: float = 0.14 + 0.21 * float(ti)
		var tr: float = radius * 1.16 * (1.0 - tf)
		var tcol: Color = roof_col.lightened(0.07) if ti % 2 == 0 else roof_col.darkened(0.10)
		_cylinder_p(maxf(tr - 0.03, 0.02), tr + 0.055, 0.13, Vector3(0.0, h + 0.36 + roof_h * tf, 0.0), tcol, tw, Vector3.ZERO, {"ink": 0.84}, 12)
	# 顶珠上的木旗杆 + 酒红小旗 + 金球
	var top_y: float = h + 0.36 + roof_h + radius * 0.12
	_cylinder_p(0.035, 0.045, 0.95, Vector3(0.0, top_y + 0.46, 0.0), CAPITAL_WOOD_DK, tw, Vector3.ZERO, {"ink": 0.82}, 6)
	_sphere_p(Vector3(0.085, 0.085, 0.085), Vector3(0.0, top_y + 0.95, 0.0), bronze, tw, Vector3.ZERO, {"ink": 0.6, "glow": 0.25, "glow_color": bronze}, 8)
	_box(Vector3(0.56, 0.055, 0.055), Vector3(0.26, top_y + 0.78, 0.0), CAPITAL_WOOD_DK, tw, Vector3.ZERO, {"ink": 0.82})
	_tri_pennant(0.62, 0.30, CAPITAL_WINE, Vector3(0.54, top_y + 0.76, 0.0), tw, 0.0, {"ink": 0.82})
	_tri_pennant(0.34, 0.22, CAPITAL_OCHRE, Vector3(0.54, top_y + 0.76, 0.03), tw, 0.0, {"ink": 0.82})
	# 塔底木门：石拱门框 + 竖木板门 + 铁铰链 + 石阶
	var dz: float = radius * 1.02
	_box(Vector3(radius * 0.62, 1.32, 0.14), Vector3(0.0, 0.66, dz), CAPITAL_WOOD_DK, tw, Vector3.ZERO, {"ink": 0.84})
	for px in [-1.0, 1.0]:
		_box(Vector3(0.14, 1.42, 0.18), Vector3(px * radius * 0.37, 0.71, dz + 0.01), stone * 1.12, tw, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(radius * 0.88, 0.2, 0.2), Vector3(0.0, 1.46, dz + 0.01), stone * 1.16, tw, Vector3.ZERO, {"ink": 0.84})
	for hy2 in [0.42, 0.95]:
		_box(Vector3(radius * 0.50, 0.055, 0.035), Vector3(0.0, hy2, dz + 0.078), CAPITAL_IRON, tw, Vector3.ZERO, {"ink": 0.76})
	_torus_p(0.032, 0.055, Vector3(radius * 0.16, 0.74, dz + 0.095), CAPITAL_IRON, tw, Vector3.ZERO, {"ink": 0.7}, Vector3(1, 1, 0.5))
	_box(Vector3(radius * 0.96, 0.11, 0.34), Vector3(0.0, 0.055, dz + 0.16), stone * 1.14, tw, Vector3.ZERO, {"ink": 0.84})
	# 正面箭窗（带石框）+ 暖光窗（带窗棂和石过梁）
	_box(Vector3(0.24, 0.62, 0.12), Vector3(0.0, h * 0.52, radius * 0.97), Color(0.09, 0.08, 0.10), tw, Vector3.ZERO, {"ink": 0.7})
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.08, 0.70, 0.15), Vector3(sx * 0.16, h * 0.52, radius * 0.965), stone * 1.12, tw, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.42, 0.08, 0.15), Vector3(0.0, h * 0.52 + 0.35, radius * 0.965), stone * 1.12, tw, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.3, 0.44, 0.12), Vector3(0.0, h * 0.74, radius * 0.93), Color(1.0, 0.72, 0.34), tw, Vector3.ZERO, {"ink": 0.3, "glow": 0.85, "glow_color": Color(1.0, 0.62, 0.26)})
	_box(Vector3(0.04, 0.44, 0.04), Vector3(0.0, h * 0.74, radius * 0.955), CAPITAL_WOOD_DK, tw, Vector3.ZERO, {"ink": 0.8})
	_box(Vector3(0.30, 0.04, 0.04), Vector3(0.0, h * 0.74, radius * 0.955), CAPITAL_WOOD_DK, tw, Vector3.ZERO, {"ink": 0.8})
	_box(Vector3(0.42, 0.08, 0.14), Vector3(0.0, h * 0.74 + 0.26, radius * 0.95), stone * 1.14, tw, Vector3.ZERO, {"ink": 0.84})
	return tw


## 中世纪木柱挂灯：石墩 + 老木柱 + 斜撑横木 + 熟铁挂链 + 铁笼油灯（发光灯芯 + 四棱铁皮顶盖 + 光晕 + 暖橙光）。yaw=0 灯臂朝 +X。
func _town_lamp(x: float, z: float, yaw: float = 0.0, energy: float = 1.0, range_m: float = 5.8, block: bool = false) -> Node3D:
	var lamp := Node3D.new()
	_town_seq += 1
	lamp.name = "TownLamp_%d" % _town_seq
	lamp.position = Vector3(x, 0.0, z)
	lamp.rotation.y = yaw
	_root.add_child(lamp)
	prop_count += 1
	var stone: Color = _tint(_theme["stone"]).lerp(Color(0.34, 0.32, 0.31), 0.65) * 0.74
	var bronze: Color = _theme["gold"] * 0.62
	# 双层石墩（下层方石 + 上层斜角石）+ 老木柱 + 铁箍 + 斜撑 + 横木
	_box(Vector3(0.52, 0.17, 0.52), Vector3(0.0, 0.085, 0.0), stone, lamp, Vector3.ZERO, {"ink": 0.86})
	_box(Vector3(0.40, 0.16, 0.40), Vector3(0.0, 0.25, 0.0), stone * 1.14, lamp, Vector3.ZERO, {"ink": 0.86})
	var base2: MeshInstance3D = _box(Vector3(0.34, 0.14, 0.34), Vector3(0.0, 0.24, 0.0), stone * 0.84, lamp, Vector3.ZERO, {"ink": 0.84})
	base2.rotation.y = PI * 0.25
	_box(Vector3(0.18, 2.18, 0.18), Vector3(0.0, 1.42, 0.0), CAPITAL_WOOD_DK, lamp, Vector3.ZERO, {"ink": 0.86})
	# 柱身两道熟铁箍 + 木销
	for iy in [0.46, 2.28]:
		_box(Vector3(0.23, 0.075, 0.23), Vector3(0.0, iy, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.78})
	_sphere_p(Vector3(0.03, 0.03, 0.03), Vector3(0.105, 1.46, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.74}, 6)
	_sphere_p(Vector3(0.03, 0.03, 0.03), Vector3(0.105, 0.92, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.74}, 6)
	# 柱顶小帽 + 主斜撑 + 副撑
	_box(Vector3(0.27, 0.09, 0.27), Vector3(0.0, 2.54, 0.0), CAPITAL_WOOD, lamp, Vector3.ZERO, {"ink": 0.84})
	var brace: MeshInstance3D = _box(Vector3(0.1, 0.86, 0.1), Vector3(0.25, 2.08, 0.0), CAPITAL_WOOD_DK, lamp, Vector3.ZERO, {"ink": 0.84})
	brace.rotation.z = deg_to_rad(-48.0)
	var brace2: MeshInstance3D = _box(Vector3(0.08, 0.46, 0.08), Vector3(0.20, 1.86, 0.0), CAPITAL_WOOD, lamp, Vector3.ZERO, {"ink": 0.84})
	brace2.rotation.z = deg_to_rad(38.0)
	_box(Vector3(0.80, 0.14, 0.14), Vector3(0.29, 2.39, 0.0), CAPITAL_WOOD_DK, lamp, Vector3.ZERO, {"ink": 0.86})
	_box(Vector3(0.09, 0.2, 0.09), Vector3(0.65, 2.39, 0.0), CAPITAL_WOOD_DK, lamp, Vector3.ZERO, {"ink": 0.84})
	# 铁钩 + 铁链（三节熟铁环相扣）
	_box(Vector3(0.065, 0.11, 0.065), Vector3(0.58, 2.32, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.78})
	_torus_p(0.042, 0.078, Vector3(0.58, 2.22, 0.0), CAPITAL_IRON, lamp, Vector3(0.0, PI * 0.5, 0.0), {"ink": 0.78}, Vector3(0.85, 1.35, 0.85))
	_torus_p(0.042, 0.078, Vector3(0.58, 2.13, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.78}, Vector3(0.85, 1.35, 0.85))
	_torus_p(0.042, 0.078, Vector3(0.58, 2.04, 0.0), CAPITAL_IRON, lamp, Vector3(0.0, PI * 0.5, 0.0), {"ink": 0.78}, Vector3(0.85, 1.35, 0.85))
	# 铁笼灯笼：发光灯芯 + 四角铁柱 + 四面腰箍 + 铁底收口 + 顶盘 + 四棱铁皮顶盖 + 尖顶饰
	_box(Vector3(0.27, 0.31, 0.27), Vector3(0.58, 1.80, 0.0), Color(1.0, 0.70, 0.34), lamp, Vector3.ZERO, {"ink": 0.45, "glow": 1.7, "glow_color": Color(1.0, 0.6, 0.24)})
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			_box(Vector3(0.048, 0.40, 0.048), Vector3(0.58 + cx * 0.148, 1.80, cz * 0.148), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.82})
	# 灯笼四面中腰细铁条 + 顶底横箍
	for fy in [1.80]:
		for cz2 in [-1.0, 1.0]:
			_box(Vector3(0.30, 0.032, 0.028), Vector3(0.58, fy, cz2 * 0.152), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.8})
			_box(Vector3(0.028, 0.032, 0.30), Vector3(0.58 + cz2 * 0.152, fy, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.8})
	_box(Vector3(0.37, 0.055, 0.37), Vector3(0.58, 1.62, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(0.34, 0.05, 0.34), Vector3(0.58, 1.565, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.82})
	_sphere_p(Vector3(0.05, 0.065, 0.05), Vector3(0.58, 1.51, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.8}, 6)
	# 顶盘 + 四坡铁皮盖 + 顶尖
	_box(Vector3(0.44, 0.045, 0.44), Vector3(0.58, 1.975, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.82})
	var cap := MeshInstance3D.new()
	var cpm := CylinderMesh.new()
	cpm.top_radius = 0.0
	cpm.bottom_radius = 0.29
	cpm.height = 0.22
	cpm.radial_segments = 4
	cpm.rings = 1
	cap.mesh = cpm
	cap.material_override = _flat_mat(CAPITAL_IRON, {"ink": 0.82})
	cap.position = Vector3(0.58, 2.10, 0.0)
	cap.rotation.y = PI * 0.25
	lamp.add_child(cap)
	_sphere_p(Vector3(0.05, 0.05, 0.05), Vector3(0.58, 2.235, 0.0), bronze, lamp, Vector3.ZERO, {"ink": 0.66, "glow": 0.25, "glow_color": bronze}, 8)
	_cylinder_p(0.0, 0.04, 0.12, Vector3(0.58, 2.32, 0.0), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.76}, 6)
	# 顶盖四角小翘檐
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			_box(Vector3(0.075, 0.05, 0.075), Vector3(0.58 + cx * 0.175, 2.03, cz * 0.175), CAPITAL_IRON, lamp, Vector3.ZERO, {"ink": 0.8})
	_glow_quad(Vector3(0.58, 1.84, 0.0), Color(1.0, 0.62, 0.30), 1.05, lamp)
	_add_light(Vector3(0.58, 1.86, 0.0), Color(1.0, 0.74, 0.48), energy, range_m, true, 0.0, lamp)
	if block:
		_add_obstacle(x, z, 0.5)
	return lamp


## 中世纪石砌水井：粗石井台 + 石沿 + 两根木柱 + 横梁 + 辘轳木轴 / 摇把 / 麻绳 / 木桶 + 小双坡旧木瓦亭顶 + 井柱小灯笼
func _town_well(x: float, z: float, r: float = 1.0) -> void:
	var stone: Color = _tint(_theme["stone"]).lerp(Color(0.38, 0.35, 0.33), 0.65) * 0.78
	var stone_hi: Color = stone * 1.12
	var well := Node3D.new()
	_town_seq += 1
	well.name = "TownWell_%d" % _town_seq
	well.position = Vector3(x, 0.0, z)
	_root.add_child(well)
	prop_count += 1
	# 井台石圈（两层砌石 + 外圈条石 + 压顶石）
	_cylinder_p(r * 1.05, r * 1.14, 0.72, Vector3(0.0, 0.36, 0.0), stone, well, Vector3.ZERO, {"ink": 0.86}, 14)
	_cylinder_p(r * 1.16, r * 1.20, 0.18, Vector3(0.0, 0.09, 0.0), stone * 0.78, well, Vector3.ZERO, {"ink": 0.86}, 14)
	for row in 2:
		var by: float = 0.22 + 0.30 * float(row)
		var cnt: int = 9
		for i in cnt:
			var a: float = TAU * (float(i) + (0.5 if row == 1 else 0.0)) / float(cnt)
			if abs(sin(a)) > 0.96:
				continue
			var bcol: Color = stone * (1.18 if (i + row) % 2 == 0 else 0.80)
			var blk: MeshInstance3D = _box(Vector3(r * 0.50, 0.25, 0.13), Vector3(cos(a) * r * 1.07, by, sin(a) * r * 1.07), bcol, well, Vector3.ZERO, {"ink": 0.86})
			blk.rotation.y = PI * 0.5 - a
	# 压顶石沿
	_cylinder_p(r * 1.09, r * 1.12, 0.14, Vector3(0.0, 0.78, 0.0), stone_hi, well, Vector3.ZERO, {"ink": 0.82}, 14)
	for i in 10:
		var a2: float = TAU * float(i) / 10.0
		var cap: MeshInstance3D = _box(Vector3(r * 0.42, 0.11, 0.18), Vector3(cos(a2) * r * 1.09, 0.865, sin(a2) * r * 1.09), stone_hi * (1.08 if i % 2 == 0 else 0.88), well, Vector3.ZERO, {"ink": 0.84})
		cap.rotation.y = PI * 0.5 - a2
	# 井口暗水（带一点幽蓝反光）
	_cylinder_p(r * 0.68, r * 0.68, 0.05, Vector3(0.0, 0.80, 0.0), Color(0.07, 0.11, 0.15), well, Vector3.ZERO, {"ink": 0.4, "glow": 0.08, "glow_color": Color(0.2, 0.34, 0.44)}, 14)
	# 两根木柱（石柱础 + 斜撑 + 铁箍）+ 横梁 + 脊檩
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.36, 0.22, 0.36), Vector3(sx * (r * 0.82), 0.11, 0.0), stone * 1.1, well, Vector3.ZERO, {"ink": 0.86})
		_box(Vector3(0.16, 2.0, 0.16), Vector3(sx * (r * 0.82), 1.20, 0.0), CAPITAL_WOOD_DK, well, Vector3.ZERO, {"ink": 0.86})
		_box(Vector3(0.21, 0.08, 0.21), Vector3(sx * (r * 0.82), 2.06, 0.0), CAPITAL_IRON, well, Vector3.ZERO, {"ink": 0.78})
		_box(Vector3(0.21, 0.08, 0.21), Vector3(sx * (r * 0.82), 0.36, 0.0), CAPITAL_IRON, well, Vector3.ZERO, {"ink": 0.78})
		# 斜撑（柱顶到横梁）
		var br: MeshInstance3D = _box(Vector3(0.09, 0.62, 0.09), Vector3(sx * (r * 0.82 - 0.21), 1.86, 0.0), CAPITAL_WOOD, well, Vector3.ZERO, {"ink": 0.84})
		br.rotation.z = -sx * deg_to_rad(42.0)
	_box(Vector3(r * 2.36, 0.15, 0.15), Vector3(0.0, 2.10, 0.0), CAPITAL_WOOD_DK, well, Vector3.ZERO, {"ink": 0.86})
	_box(Vector3(r * 2.10, 0.10, 0.10), Vector3(0.0, 2.58, 0.0), CAPITAL_WOOD_DK, well, Vector3.ZERO, {"ink": 0.84})
	# 辘轳木轴 + 三圈缠绳 + 铁摇轮（轮圈四辐 + 握把）
	_cylinder_p(0.085, 0.085, r * 1.8, Vector3(0.0, 1.46, 0.0), CAPITAL_WOOD, well, Vector3(0.0, 0.0, PI * 0.5), {"ink": 0.82}, 10)
	for rx in [-0.16, -0.04, 0.08]:
		_torus_p(0.075, 0.125, Vector3(rx, 1.46, 0.0), Color(0.58, 0.50, 0.34), well, Vector3(0.0, 0.0, PI * 0.5), {"ink": 0.78})
	var wx: float = r * 0.82 + 0.17
	_torus_p(0.27, 0.35, Vector3(wx, 1.46, 0.0), CAPITAL_WOOD_DK, well, Vector3(0.0, 0.0, PI * 0.5), {"ink": 0.82})
	for si in 4:
		var sa: float = PI * 0.25 * float(si)
		_box(Vector3(0.055, 0.56, 0.075), Vector3(wx, 1.46, 0.0), CAPITAL_WOOD, well, Vector3(sa, 0.0, 0.0), {"ink": 0.82})
	_box(Vector3(0.11, 0.11, 0.24), Vector3(wx + 0.02, 1.46 + 0.32, 0.0), CAPITAL_WOOD, well, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(0.22, 0.075, 0.075), Vector3(wx + 0.14, 1.46 + 0.34, 0.0), CAPITAL_WOOD_DK, well, Vector3.ZERO, {"ink": 0.82})
	# 麻绳 + 吊着的木桶（桶身木条 + 两道铁箍 + 提梁）
	_box(Vector3(0.05, 0.42, 0.05), Vector3(0.0, 1.26, 0.0), Color(0.58, 0.50, 0.34), well, Vector3.ZERO, {"ink": 0.78})
	_cylinder_p(0.155, 0.125, 0.30, Vector3(0.0, 0.98, 0.0), CAPITAL_WOOD, well, Vector3.ZERO, {"ink": 0.84}, 10)
	_torus_p(0.145, 0.175, Vector3(0.0, 1.085, 0.0), CAPITAL_IRON, well, Vector3.ZERO, {"ink": 0.78})
	_torus_p(0.135, 0.165, Vector3(0.0, 0.885, 0.0), CAPITAL_IRON, well, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(0.03, 0.13, 0.03), Vector3(-0.13, 1.19, 0.0), CAPITAL_IRON, well, Vector3(0.0, 0.0, 0.32), {"ink": 0.78})
	_box(Vector3(0.03, 0.13, 0.03), Vector3(0.13, 1.19, 0.0), CAPITAL_IRON, well, Vector3(0.0, 0.0, -0.32), {"ink": 0.78})
	# 亭顶：山墙木板 + 双坡旧木瓦（叠三层瓦条）+ 檐口封板 + 檩条头 + 屋脊
	for sx in [-1.0, 1.0]:
		var gm := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.left_to_right = 0.5
		pm.size = Vector3(r * 2.02, r * 0.60, 0.10)
		gm.mesh = pm
		gm.material_override = _flat_mat(CAPITAL_WOOD, {"ink": 0.84})
		gm.position = Vector3(sx * r * 1.16, 2.05 + r * 0.30, 0.0)
		gm.rotation.y = PI * 0.5
		well.add_child(gm)
	var ang: float = deg_to_rad(36.0)
	for sz in [-1.0, 1.0]:
		var panel: MeshInstance3D = _box(Vector3(r * 2.5, 0.09, r * 0.92), Vector3(0.0, 2.36, sz * r * 0.28), CAPITAL_SHINGLE, well, Vector3.ZERO, {"ink": 0.84})
		panel.rotation.x = sz * ang
		# 三层叠瓦条（沿坡面）
		for ri in 3:
			var lz: float = (-0.26 + 0.26 * float(ri)) * r
			var y0: float = 0.06
			var sy2: float = y0 * cos(ang) - lz * sz * sin(ang)
			var sz2: float = y0 * sz * sin(ang) + lz * cos(ang)
			var scol: Color = CAPITAL_SHINGLE.lightened(0.14) if ri % 2 == 0 else CAPITAL_SHINGLE.darkened(0.16)
			_box(Vector3(r * 2.54, 0.05, r * 0.32), Vector3(0.0, 2.36 + sy2, sz * r * 0.28 + sz2), scol, well, Vector3(sz * ang, 0.0, 0.0), {"ink": 0.84})
		# 檐口封板 + 檩条头
		_box(Vector3(r * 2.62, 0.11, 0.12), Vector3(0.0, 2.05, sz * r * 0.65), CAPITAL_WOOD_DK, well, Vector3.ZERO, {"ink": 0.86})
		for px in [-0.62, -0.31, 0.0, 0.31, 0.62]:
			_box(Vector3(0.10, 0.11, 0.22), Vector3(px * r, 2.10, sz * r * 0.55), CAPITAL_WOOD, well, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(r * 2.68, 0.12, 0.15), Vector3(0.0, 2.66, 0.0), CAPITAL_WOOD_DK, well, Vector3.ZERO, {"ink": 0.86})
	_sphere_p(Vector3(0.07, 0.08, 0.07), Vector3(0.0, 2.76, 0.0), CAPITAL_IRON, well, Vector3.ZERO, {"ink": 0.8}, 8)
	# 井柱小灯笼（铁笼 + 顶盖 + 挂钩）
	var lx: float = -r * 0.82 - 0.17
	_box(Vector3(0.065, 0.11, 0.065), Vector3(-r * 0.82 - 0.08, 1.72, 0.0), CAPITAL_IRON, well, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(0.2, 0.24, 0.2), Vector3(lx, 1.55, 0.0), Color(1.0, 0.70, 0.34), well, Vector3.ZERO, {"ink": 0.45, "glow": 1.35, "glow_color": Color(1.0, 0.6, 0.24)})
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			_box(Vector3(0.032, 0.29, 0.032), Vector3(lx + cx * 0.112, 1.55, cz * 0.112), CAPITAL_IRON, well, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(0.27, 0.05, 0.27), Vector3(lx, 1.71, 0.0), CAPITAL_IRON, well, Vector3.ZERO, {"ink": 0.82})
	_cylinder_p(0.0, 0.20, 0.14, Vector3(lx, 1.80, 0.0), CAPITAL_IRON, well, Vector3(0.0, PI * 0.25, 0.0), {"ink": 0.82}, 4)
	_glow_quad(Vector3(lx, 1.57, 0.0), Color(1.0, 0.62, 0.30), 0.9, well)
	_add_light(Vector3(lx, 1.6, 0.0), Color(1.0, 0.74, 0.48), 0.6, 5.2, true, 0.0, well)
	_add_obstacle(x, z, r + 0.5)


## 中世纪王都纪念石像：三层石基座 + 凹嵌纹章铜牌 + 披风骑士王立像（十字剑拄地、板甲、肩甲、头盔王冠、石披风褶皱）
func _town_statue(x: float, z: float, yaw: float = 0.0, sc: float = 1.0, tone: Color = Color.WHITE) -> Node3D:
	var st := Node3D.new()
	_town_seq += 1
	st.name = "TownStatue_%d" % _town_seq
	st.position = Vector3(x, 0.0, z)
	st.rotation.y = yaw
	st.scale = Vector3(sc, sc, sc)
	_root.add_child(st)
	prop_count += 1
	var stone_base: Color = (_tint(_theme["stone"]) * 0.46).lerp(Color(0.30, 0.32, 0.40), 0.35) * tone
	var marble: Color = (_tint(_theme["stone"]) * 0.60).lerp(Color(0.60, 0.62, 0.66), 0.45) * tone
	var marble_dk: Color = marble * 0.80
	var marble_hi: Color = marble * 1.10
	var bronze: Color = _theme["gold"] * 0.58 * tone
	var iron_dk: Color = Color(0.12, 0.13, 0.17) * tone
	# 三层石基座 + 底部倒角 + 顶部压板
	_box(Vector3(1.48, 0.16, 1.48), Vector3(0.0, 0.08, 0.0), stone_base * 0.86, st, Vector3.ZERO, {"ink": 0.86})
	_box(Vector3(1.24, 0.14, 1.24), Vector3(0.0, 0.23, 0.0), stone_base * 0.94, st, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.92, 1.06, 0.92), Vector3(0.0, 0.83, 0.0), stone_base, st, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(1.06, 0.09, 1.06), Vector3(0.0, 0.37, 0.0), stone_base * 1.10, st, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(1.10, 0.11, 1.10), Vector3(0.0, 1.40, 0.0), stone_base * 1.10, st, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(1.26, 0.10, 1.26), Vector3(0.0, 1.50, 0.0), stone_base * 0.96, st, Vector3.ZERO, {"ink": 0.84})
	# 四角壁柱 + 柱头/柱础
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.115, 0.98, 0.115), Vector3(sx * 0.41, 0.87, sz * 0.41), stone_base * 1.08, st, Vector3.ZERO, {"ink": 0.84})
			_box(Vector3(0.15, 0.055, 0.15), Vector3(sx * 0.41, 0.38, sz * 0.41), stone_base * 1.18, st, Vector3.ZERO, {"ink": 0.82})
			_box(Vector3(0.15, 0.055, 0.15), Vector3(sx * 0.41, 1.36, sz * 0.41), stone_base * 1.18, st, Vector3.ZERO, {"ink": 0.82})
			_sphere_p(Vector3(0.075, 0.075, 0.075), Vector3(sx * 0.50, 1.585, sz * 0.50), stone_base * 1.10, st, Vector3.ZERO, {"ink": 0.82}, 8)
	# 正面凹嵌纹章牌：深色底 + 石框 + 铜盾 + 王冠 + 铜铭牌
	_box(Vector3(0.52, 0.60, 0.035), Vector3(0.0, 0.88, 0.452), stone_base * 0.62, st, Vector3.ZERO, {"ink": 0.80})
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.055, 0.67, 0.055), Vector3(sx * 0.28, 0.88, 0.468), stone_base * 1.22, st, Vector3.ZERO, {"ink": 0.80})
	for yy in [0.56, 1.20]:
		_box(Vector3(0.60, 0.055, 0.055), Vector3(0.0, yy, 0.468), stone_base * 1.22, st, Vector3.ZERO, {"ink": 0.80})
	# 铜盾徽（圆形盾 + 十字）
	_cylinder_p(0.155, 0.155, 0.035, Vector3(0.0, 0.91, 0.482), bronze * 0.86, st, Vector3(PI * 0.5, 0.0, 0.0), {"ink": 0.74}, 16)
	_torus_p(0.135, 0.175, Vector3(0.0, 0.91, 0.495), bronze * 1.12, st, Vector3(PI * 0.5, 0.0, 0.0), {"ink": 0.74}, Vector3.ONE)
	_box(Vector3(0.05, 0.25, 0.025), Vector3(0.0, 0.91, 0.512), bronze * 1.22, st, Vector3.ZERO, {"ink": 0.68})
	_box(Vector3(0.25, 0.05, 0.025), Vector3(0.0, 0.91, 0.512), bronze * 1.22, st, Vector3.ZERO, {"ink": 0.68})
	_sphere_p(Vector3(0.032, 0.032, 0.025), Vector3(0.0, 0.91, 0.522), _theme["gold"] * 0.9, st, Vector3.ZERO, {"ink": 0.6}, 8)
	# 铭牌 + 小铆钉
	_box(Vector3(0.34, 0.085, 0.028), Vector3(0.0, 0.625, 0.478), bronze * 0.78, st, Vector3.ZERO, {"ink": 0.72})
	for rx in [-0.14, 0.14]:
		_sphere_p(Vector3(0.018, 0.018, 0.015), Vector3(rx, 0.625, 0.496), bronze * 1.24, st, Vector3.ZERO, {"ink": 0.66}, 6)

	# ---------------- 骑士王立像（石雕） ----------------
	# 基座顶石板
	_box(Vector3(0.66, 0.06, 0.66), Vector3(0.0, 1.575, 0.0), marble_dk, st, Vector3.ZERO, {"ink": 0.82})
	# 石披风（背后 3 片带褶的厚石片，下摆外张）
	for ci in 3:
		var cw: float = [0.50, 0.36, 0.22][ci]
		var cx: float = [0.0, -0.27, 0.27][ci]
		var cl: float = [1.08, 0.96, 0.94][ci]
		var cz: float = -0.235 - 0.02 * float(ci % 2)
		var cape: MeshInstance3D = _box(Vector3(cw, cl, 0.065), Vector3(cx, 2.24 - (0.06 if ci > 0 else 0.0), cz), marble_dk * (0.92 if ci == 0 else 0.84), st, Vector3(deg_to_rad(5.0), 0.0, deg_to_rad(4.0 if ci == 1 else (-4.0 if ci == 2 else 0.0))), {"ink": 0.84})
		cape.rotation.x = deg_to_rad(-4.0)
		# 披风褶皱棱线
		_box(Vector3(0.045, cl * 0.86, 0.035), Vector3(cx + 0.10, 2.25, cz - 0.045), marble_dk * 0.72, st, Vector3(deg_to_rad(-4.0), 0.0, deg_to_rad(3.0)), {"ink": 0.78})
		_box(Vector3(0.04, cl * 0.80, 0.035), Vector3(cx - 0.11, 2.27, cz - 0.045), marble_dk * 0.70, st, Vector3(deg_to_rad(-4.0), 0.0, deg_to_rad(-2.0)), {"ink": 0.78})
	# 双腿胫甲 + 铁靴 + 膝甲
	for sx in [-1.0, 1.0]:
		_cylinder_p(0.088, 0.108, 0.50, Vector3(sx * 0.145, 1.83, 0.0), marble, st, Vector3.ZERO, {"ink": 0.84}, 10)
		_box(Vector3(0.19, 0.09, 0.30), Vector3(sx * 0.145, 1.615, 0.055), marble_dk, st, Vector3.ZERO, {"ink": 0.84})
		_box(Vector3(0.15, 0.065, 0.27), Vector3(sx * 0.145, 1.60, 0.105), marble_hi * 0.94, st, Vector3.ZERO, {"ink": 0.80})
		_box(Vector3(0.05, 0.30, 0.035), Vector3(sx * 0.145, 1.84, 0.108), marble_hi, st, Vector3.ZERO, {"ink": 0.78})
		_sphere_p(Vector3(0.105, 0.105, 0.115), Vector3(sx * 0.145, 2.075, 0.055), marble_hi, st, Vector3.ZERO, {"ink": 0.84}, 10)
	# 板甲战裙（一圈甲片 + 腰带）
	_cylinder_p(0.245, 0.335, 0.34, Vector3(0.0, 2.25, 0.0), marble, st, Vector3.ZERO, {"ink": 0.84}, 12)
	for ai in 7:
		var ang: float = deg_to_rad(-78.0 + float(ai) * 26.0)
		var ax: float = sin(ang) * 0.305
		var az: float = cos(ang) * 0.305 + 0.01
		var tap: MeshInstance3D = _box(Vector3(0.12, 0.27, 0.045), Vector3(ax, 2.24, az), marble_hi if ai % 2 == 0 else marble * 0.92, st, Vector3.ZERO, {"ink": 0.80})
		tap.rotation.y = ang
		for rx in [-1.0, 1.0]:
			_sphere_p(Vector3(0.018, 0.018, 0.018), Vector3(ax + sin(ang + PI * 0.5) * rx * 0.035, 2.335, az + cos(ang + PI * 0.5) * rx * 0.035 + 0.022), bronze * 0.9, st, Vector3.ZERO, {"ink": 0.66}, 6)
	_torus_p(0.255, 0.315, Vector3(0.0, 2.44, 0.0), bronze * 0.82, st, Vector3.ZERO, {"ink": 0.78}, Vector3(1.0, 1.0, 1.0))
	_box(Vector3(0.16, 0.16, 0.05), Vector3(0.0, 2.44, 0.315), bronze * 1.05, st, Vector3.ZERO, {"ink": 0.74})
	_sphere_p(Vector3(0.038, 0.038, 0.03), Vector3(0.0, 2.44, 0.345), _theme["gold"] * 0.86, st, Vector3.ZERO, {"ink": 0.62}, 8)
	# 胸甲 + 腹甲棱线 + 领甲
	_cylinder_p(0.285, 0.24, 0.44, Vector3(0.0, 2.65, 0.0), marble, st, Vector3.ZERO, {"ink": 0.84}, 12)
	_sphere_p(Vector3(0.235, 0.245, 0.125), Vector3(0.0, 2.69, 0.185), marble_hi, st, Vector3.ZERO, {"ink": 0.82}, 12)
	_box(Vector3(0.035, 0.42, 0.03), Vector3(0.0, 2.63, 0.312), marble_dk * 0.88, st, Vector3.ZERO, {"ink": 0.76})
	for ry in [2.585, 2.675, 2.765]:
		_box(Vector3(0.35, 0.028, 0.03), Vector3(0.0, ry, 0.292 + (ry - 2.585) * 0.10), marble_dk * 0.86, st, Vector3.ZERO, {"ink": 0.74})
	# 胸前小盾徽
	_cylinder_p(0.070, 0.070, 0.022, Vector3(0.0, 2.735, 0.314), bronze * 0.92, st, Vector3(PI * 0.5, 0.0, 0.0), {"ink": 0.68}, 12)
	_torus_p(0.060, 0.082, Vector3(0.0, 2.735, 0.326), bronze * 1.14, st, Vector3(PI * 0.5, 0.0, 0.0), {"ink": 0.68}, Vector3.ONE)
	_torus_p(0.10, 0.17, Vector3(0.0, 2.885, 0.0), marble_dk, st, Vector3.ZERO, {"ink": 0.82}, Vector3(1.0, 0.8, 1.0))
	# 肩甲（双层）+ 肩部铆钉 + 披风搭扣
	for sx in [-1.0, 1.0]:
		_sphere_p(Vector3(0.185, 0.135, 0.185), Vector3(sx * 0.335, 2.815, 0.0), marble_hi, st, Vector3.ZERO, {"ink": 0.84}, 12)
		_sphere_p(Vector3(0.155, 0.105, 0.165), Vector3(sx * 0.37, 2.715, 0.0), marble, st, Vector3.ZERO, {"ink": 0.82}, 10)
		_torus_p(0.125, 0.17, Vector3(sx * 0.335, 2.80, 0.0), bronze * 0.74, st, Vector3.ZERO, {"ink": 0.74}, Vector3(1.0, 0.72, 1.0))
		_sphere_p(Vector3(0.035, 0.035, 0.03), Vector3(sx * 0.33, 2.80, 0.165), bronze * 1.12, st, Vector3.ZERO, {"ink": 0.64}, 8)
		# 手臂：肩→肘→握剑双手
		_limb_p(Vector3(sx * 0.33, 2.76, 0.02), Vector3(sx * 0.255, 2.55, 0.16), 0.095, 0.105, marble, st, {"ink": 0.84}, 10)
		_sphere_p(Vector3(0.095, 0.095, 0.10), Vector3(sx * 0.255, 2.54, 0.17), marble_hi, st, Vector3.ZERO, {"ink": 0.82}, 10)
		_limb_p(Vector3(sx * 0.255, 2.54, 0.17), Vector3(sx * 0.085, 2.59, 0.315), 0.082, 0.075, marble, st, {"ink": 0.84}, 10)
		_cylinder_p(0.088, 0.078, 0.10, Vector3(sx * 0.20, 2.585, 0.225), marble_hi, st, Vector3(deg_to_rad(-57.0), 0.0, sx * deg_to_rad(38.0)), {"ink": 0.80}, 8)
	# 头颈 + 锁甲护颈 + 头盔 + 面甲 + 王冠
	_cylinder_p(0.095, 0.115, 0.12, Vector3(0.0, 2.94, 0.0), marble_dk, st, Vector3.ZERO, {"ink": 0.82}, 10)
	_sphere_p(Vector3(0.165, 0.195, 0.175), Vector3(0.0, 3.10, 0.015), marble_hi, st, Vector3.ZERO, {"ink": 0.84}, 12)
	# 圆顶头盔 + 眉甲 + 护鼻 + 眼缝 + 护颊 + 盔顶脊
	_sphere_p(Vector3(0.178, 0.175, 0.185), Vector3(0.0, 3.135, 0.005), marble, st, Vector3.ZERO, {"ink": 0.84}, 12)
	_box(Vector3(0.30, 0.045, 0.06), Vector3(0.0, 3.105, 0.162), marble_dk * 0.86, st, Vector3.ZERO, {"ink": 0.80})
	_box(Vector3(0.035, 0.15, 0.035), Vector3(0.0, 3.055, 0.180), marble_hi, st, Vector3.ZERO, {"ink": 0.76})
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.028, 0.025, 0.02), Vector3(sx * 0.075, 3.062, 0.184), iron_dk, st, Vector3.ZERO, {"ink": 0.5})
		_sphere_p(Vector3(0.065, 0.11, 0.085), Vector3(sx * 0.125, 3.025, 0.09), marble, st, Vector3.ZERO, {"ink": 0.80}, 10)
		_cylinder_p(0.026, 0.026, 0.24, Vector3(sx * 0.24, 3.09, -0.02), marble_dk * 0.92, st, Vector3(deg_to_rad(-22.0), 0.0, sx * deg_to_rad(28.0)), {"ink": 0.76}, 8)
		_cone_p(0.038, 0.16, Vector3(sx * 0.30, 2.98, -0.06), marble_dk, st, Vector3(deg_to_rad(-20.0), 0.0, sx * deg_to_rad(36.0)))
	_box(Vector3(0.05, 0.215, 0.27), Vector3(0.0, 3.21, 0.0), marble_hi, st, Vector3.ZERO, {"ink": 0.78})
	# 王冠（铜圈 + 6 个冠齿 + 宝珠）
	_torus_p(0.135, 0.178, Vector3(0.0, 3.245, 0.015), bronze, st, Vector3.ZERO, {"ink": 0.76}, Vector3(1.0, 1.0, 1.0))
	_box(Vector3(0.32, 0.035, 0.32), Vector3(0.0, 3.268, 0.015), bronze * 1.08, st, Vector3.ZERO, {"ink": 0.74})
	for ci2 in 6:
		var ang2: float = deg_to_rad(float(ci2) * 60.0 + 30.0)
		var hh: float = 0.15 if ci2 % 2 == 0 else 0.105
		_cone_p(0.048, hh, Vector3(sin(ang2) * 0.145, 3.34 + hh * 0.36, 0.015 + cos(ang2) * 0.145), bronze * 1.06, st, Vector3.ZERO)
		_sphere_p(Vector3(0.026, 0.026, 0.026), Vector3(sin(ang2) * 0.145, 3.35 + hh * 0.92, 0.015 + cos(ang2) * 0.145), _theme["gold"] * 1.0, st, Vector3.ZERO, {"ink": 0.62}, 6)
	_cone_p(0.052, 0.17, Vector3(0.0, 3.40, 0.15), bronze * 1.12, st, Vector3.ZERO)
	_sphere_p(Vector3(0.03, 0.03, 0.03), Vector3(0.0, 3.495, 0.15), _theme["gold"], st, Vector3.ZERO, {"ink": 0.6}, 8)
	# 双手握剑 + 十字巨剑拄地（剑尖落在基座顶）
	_box(Vector3(0.105, 0.80, 0.04), Vector3(0.0, 1.985, 0.365), marble_hi * 0.98, st, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(0.022, 0.74, 0.02), Vector3(0.0, 1.985, 0.392), marble_dk * 0.80, st, Vector3.ZERO, {"ink": 0.72})
	_cone_p(0.062, 0.16, Vector3(0.0, 1.57, 0.365), marble_hi, st, Vector3(PI, 0.0, 0.0))
	_box(Vector3(0.44, 0.075, 0.085), Vector3(0.0, 2.395, 0.365), bronze * 0.94, st, Vector3.ZERO, {"ink": 0.78})
	for sx in [-1.0, 1.0]:
		_sphere_p(Vector3(0.045, 0.045, 0.045), Vector3(sx * 0.225, 2.395, 0.365), bronze * 1.1, st, Vector3.ZERO, {"ink": 0.72}, 8)
	_cylinder_p(0.036, 0.036, 0.20, Vector3(0.0, 2.515, 0.365), marble_dk, st, Vector3.ZERO, {"ink": 0.78}, 8)
	_sphere_p(Vector3(0.075, 0.075, 0.075), Vector3(0.0, 2.655, 0.365), bronze * 1.04, st, Vector3.ZERO, {"ink": 0.76}, 10)
	for sx in [-1.0, 1.0]:
		_sphere_p(Vector3(0.085, 0.07, 0.09), Vector3(sx * 0.085, 2.59, 0.335), marble_hi, st, Vector3.ZERO, {"ink": 0.80}, 10)
	# 风化：青苔斑 + 石裂线
	_sphere_p(Vector3(0.16, 0.035, 0.13), Vector3(0.30, 1.58, 0.26), Color(0.28, 0.40, 0.24), st, Vector3.ZERO, {"ink": 0.74}, 8)
	_sphere_p(Vector3(0.11, 0.028, 0.10), Vector3(-0.33, 1.78, -0.20), Color(0.26, 0.38, 0.22), st, Vector3.ZERO, {"ink": 0.74}, 8)
	_box(Vector3(0.018, 0.24, 0.02), Vector3(-0.19, 0.96, 0.474), stone_base * 0.35, st, Vector3(0.0, 0.0, deg_to_rad(18.0)), {"ink": 0.5})
	_box(Vector3(0.016, 0.16, 0.02), Vector3(-0.13, 2.25, 0.318), marble_dk * 0.55, st, Vector3(0.0, 0.0, deg_to_rad(-24.0)), {"ink": 0.5})
	_add_obstacle(x, z, 0.82 * sc)
	return st


## 中世纪市集木摊：四根原木柱 + 木板柜台 / 支腿 + 亚麻桌布 + 打补丁的倾斜布棚（无条纹）+ 破边垂布 + 面包 / 苹果 / 麻袋 / 陶罐 + 悬挂木牌（几何图案当招牌，不用文字）
func _town_booth(x: float, z: float, rot_y: float, w: float = 2.8, d: float = 1.5, cloth_col: Color = CAPITAL_LINEN, trim_col: Color = CAPITAL_WINE, kind: String = "wares") -> Node3D:
	var booth := Node3D.new()
	_town_seq += 1
	booth.name = "TownBooth_%d" % _town_seq
	booth.position = Vector3(x, 0.0, z)
	booth.rotation.y = rot_y
	_root.add_child(booth)
	prop_count += 1
	var wood: Color = CAPITAL_WOOD
	var wood_dk: Color = CAPITAL_WOOD_DK
	# 四根带树皮质感的原木柱（石柱础 + 铁箍 + 侧栏 + 斜撑）：后高前低
	for sx in [-1.0, 1.0]:
		var fz: float = -0.08
		var bz2: float = -d * 0.5 + 0.06
		_box(Vector3(0.28, 0.14, 0.28), Vector3(sx * (w * 0.5 - 0.08), 0.07, fz), Color(0.40, 0.38, 0.37), booth, Vector3.ZERO, {"ink": 0.84})
		_box(Vector3(0.28, 0.14, 0.28), Vector3(sx * (w * 0.5 - 0.08), 0.07, bz2), Color(0.40, 0.38, 0.37), booth, Vector3.ZERO, {"ink": 0.84})
		_cylinder_p(0.068, 0.082, 2.12, Vector3(sx * (w * 0.5 - 0.08), 1.06, fz), wood_dk, booth, Vector3.ZERO, {"ink": 0.84}, 8)
		_cylinder_p(0.068, 0.082, 2.24, Vector3(sx * (w * 0.5 - 0.08), 1.12, bz2), wood_dk, booth, Vector3.ZERO, {"ink": 0.84}, 8)
		_box(Vector3(0.17, 0.06, 0.17), Vector3(sx * (w * 0.5 - 0.08), 2.10, fz), CAPITAL_IRON, booth, Vector3.ZERO, {"ink": 0.78})
		_box(Vector3(0.17, 0.06, 0.17), Vector3(sx * (w * 0.5 - 0.08), 0.55, fz), CAPITAL_IRON, booth, Vector3.ZERO, {"ink": 0.78})
		# 侧栏横木 + 侧斜撑
		_box(Vector3(0.07, 0.08, d * 0.72), Vector3(sx * (w * 0.5 - 0.08), 0.62, (fz + bz2) * 0.5), wood, booth, Vector3.ZERO, {"ink": 0.84})
		var sb: MeshInstance3D = _box(Vector3(0.06, 0.74, 0.06), Vector3(sx * (w * 0.5 - 0.08), 1.36, bz2 + 0.16), wood, booth, Vector3.ZERO, {"ink": 0.84})
		sb.rotation.x = deg_to_rad(-38.0)
		# 前檐撑杆：从柱顶托住布棚前沿
		var strut: MeshInstance3D = _box(Vector3(0.06, 0.68, 0.06), Vector3(sx * (w * 0.5 - 0.08), 2.20, -0.30), wood, booth, Vector3.ZERO, {"ink": 0.84})
		strut.rotation.x = deg_to_rad(38.0)
	# 前檐横梁 + 后梁
	_box(Vector3(w * 1.02, 0.11, 0.11), Vector3(0.0, 2.11, -0.06), wood_dk, booth, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(w * 0.98, 0.09, 0.09), Vector3(0.0, 2.22, -d * 0.5 + 0.06), wood_dk, booth, Vector3.ZERO, {"ink": 0.84})
	# 柜台：竖木板拼成的前挡板（7 块，深浅错落）+ 上下横档 + 斜撑 + 板台面 + 前鼻线
	_box(Vector3(w * 0.9, 0.1, d * 0.56), Vector3(0.0, 0.88, d * 0.10), wood, booth, Vector3.ZERO, {"ink": 0.84})
	var planks: int = 7
	var pw: float = (w * 0.86) / float(planks)
	for pi in planks:
		var px: float = -w * 0.43 + (float(pi) + 0.5) * pw
		var pcol: Color = wood_dk.lightened(0.08) if pi % 2 == 0 else wood_dk.darkened(0.06)
		_box(Vector3(pw - 0.018, 0.5, 0.055), Vector3(px, 0.56, d * 0.36 + 0.012 * float(pi % 2)), pcol, booth, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(w * 0.9, 0.075, 0.08), Vector3(0.0, 0.80, d * 0.385), wood, booth, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(w * 0.9, 0.075, 0.08), Vector3(0.0, 0.32, d * 0.385), wood, booth, Vector3.ZERO, {"ink": 0.84})
	for sx in [-1.0, 1.0]:
		var cb: MeshInstance3D = _box(Vector3(0.07, 0.62, 0.06), Vector3(sx * w * 0.22, 0.56, d * 0.375), wood, booth, Vector3.ZERO, {"ink": 0.84})
		cb.rotation.z = sx * deg_to_rad(34.0)
	_box(Vector3(w * 0.93, 0.075, 0.08), Vector3(0.0, 0.908, d * 0.385), CAPITAL_WOOD_DK, booth, Vector3.ZERO, {"ink": 0.84})
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.09, 0.82, 0.09), Vector3(sx * w * 0.4, 0.41, d * 0.10 + sz * d * 0.2), wood_dk, booth, Vector3.ZERO, {"ink": 0.82})
			# 柜台脚端小横撑
			_box(Vector3(0.07, 0.07, d * 0.4), Vector3(sx * w * 0.4, 0.16, d * 0.10), wood_dk, booth, Vector3.ZERO, {"ink": 0.82})
	# 亚麻桌布（台面 + 前垂三段带褶 + 暗金流苏边 + 侧垂）
	_box(Vector3(w * 0.54, 0.035, d * 0.54), Vector3(-w * 0.11, 0.95, d * 0.10), trim_col, booth, Vector3.ZERO, {"ink": 0.78})
	for ti in 3:
		var tw2: float = w * 0.54 / 3.0
		var tx: float = -w * 0.11 - w * 0.27 + (float(ti) + 0.5) * tw2
		var th2: float = 0.34 - 0.035 * float(ti % 2)
		_box(Vector3(tw2 - 0.03, th2, 0.03), Vector3(tx, 0.945 - th2 * 0.5, d * 0.385 + 0.02 + 0.012 * float(ti % 2)), trim_col * (1.08 if ti % 2 == 0 else 0.86), booth, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(w * 0.53, 0.035, 0.035), Vector3(-w * 0.11, 0.615, d * 0.405), _theme["gold"] * 0.72, booth, Vector3.ZERO, {"ink": 0.76})
	# 倾斜亚麻布棚：整块亚麻布 + 补丁 + 前沿木卷杆 + 补丁缝线 + 5 段破边垂布（长短不一）
	var canopy_d: float = d * 0.52 + 0.18
	var roof_pivot := Node3D.new()
	roof_pivot.position = Vector3(0.0, 2.27, -d * 0.30)
	roof_pivot.rotation.x = deg_to_rad(16.0)
	booth.add_child(roof_pivot)
	_box(Vector3(w + 0.24, 0.06, canopy_d), Vector3(0.0, 0.0, 0.0), cloth_col, roof_pivot, Vector3.ZERO, {"ink": 0.78})
	_cylinder_p(0.05, 0.05, w + 0.34, Vector3(0.0, -0.025, canopy_d * 0.5), wood_dk, roof_pivot, Vector3(0.0, 0.0, PI * 0.5), {"ink": 0.84}, 8)
	_box(Vector3(0.52, 0.075, 0.28), Vector3(-w * 0.28, 0.008, -0.08), cloth_col.darkened(0.2), roof_pivot, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(0.3, 0.075, 0.32), Vector3(w * 0.31, 0.008, 0.10), trim_col.darkened(0.12), roof_pivot, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(0.36, 0.075, 0.24), Vector3(w * 0.06, 0.008, -0.16), CAPITAL_OCHRE.darkened(0.15), roof_pivot, Vector3.ZERO, {"ink": 0.78})
	# 补丁缝线（暗色细边）
	_box(Vector3(0.56, 0.03, 0.035), Vector3(-w * 0.28, 0.05, 0.06), cloth_col.darkened(0.32), roof_pivot, Vector3.ZERO, {"ink": 0.74})
	_box(Vector3(0.34, 0.03, 0.035), Vector3(w * 0.31, 0.05, 0.26), cloth_col.darkened(0.28), roof_pivot, Vector3.ZERO, {"ink": 0.74})
	for i in 5:
		var vw: float = (w + 0.16) / 5.0
		var vx: float = -w * 0.5 - 0.08 + (float(i) + 0.5) * vw
		var vh: float = 0.18 + 0.06 * float((i * 2) % 3) / 2.0
		_box(Vector3(vw - 0.025, vh, 0.045), Vector3(vx, 2.115 - vh * 0.5, -d * 0.30 + canopy_d * 0.5 * 0.96 + 0.02), cloth_col * (1.04 if i % 2 == 0 else 0.86), booth, Vector3.ZERO, {"ink": 0.76})
	# 柜台货品 —— 面包：三个椭圆烤面包（划口）+ 木托盘
	if kind == "bread":
		_box(Vector3(w * 0.50, 0.045, d * 0.30), Vector3(-w * 0.16, 0.995, d * 0.14), wood, booth, Vector3.ZERO, {"ink": 0.82})
		for i in 3:
			var bx: float = -w * 0.30 + float(i) * 0.34
			var bcol: Color = Color(0.72, 0.49, 0.25) if i != 1 else Color(0.80, 0.60, 0.32)
			_sphere_p(Vector3(0.17, 0.085, 0.115), Vector3(bx, 1.065, d * 0.14 + 0.02 * float(i % 2)), bcol, booth, Vector3(0.0, 0.25 * float(i - 1), 0.0), {"ink": 0.76}, 10)
			for si in 2:
				var sc: MeshInstance3D = _box(Vector3(0.025, 0.03, 0.13), Vector3(bx - 0.04 + float(si) * 0.08, 1.135, d * 0.14), Color(0.52, 0.34, 0.17), booth, Vector3(0.0, 0.25 * float(i - 1), 0.0), {"ink": 0.7})
				sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 水果：木条箱 + 六个圆苹果（红 / 青 / 黄）
	else:
		var cx0: float = w * 0.12
		var cz0: float = d * 0.12
		_box(Vector3(0.62, 0.045, 0.42), Vector3(cx0, 0.975, cz0), wood, booth, Vector3.ZERO, {"ink": 0.82})
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.62, 0.055, 0.05), Vector3(cx0, 1.065, cz0 + sx * 0.195), wood_dk, booth, Vector3.ZERO, {"ink": 0.82})
			_box(Vector3(0.62, 0.055, 0.05), Vector3(cx0, 1.005, cz0 + sx * 0.195), wood_dk, booth, Vector3.ZERO, {"ink": 0.82})
			_box(Vector3(0.05, 0.11, 0.42), Vector3(cx0 + sx * 0.285, 1.03, cz0), wood_dk, booth, Vector3.ZERO, {"ink": 0.82})
		var apple_cols: Array = [Color(0.74, 0.18, 0.15), Color(0.78, 0.60, 0.20), Color(0.42, 0.60, 0.24), Color(0.72, 0.15, 0.13), Color(0.80, 0.42, 0.18), Color(0.76, 0.22, 0.16)]
		for ai in 6:
			var acol: Color = apple_cols[ai]
			var ax: float = cx0 + (-0.19 + 0.19 * float(ai % 3)) + 0.02 * float(ai / 3)
			var az: float = cz0 + (-0.09 + 0.18 * float(ai / 3))
			var ay: float = 1.065 + (0.01 if ai >= 3 else 0.0)
			_sphere_p(Vector3(0.075, 0.072, 0.075), Vector3(ax, ay, az), acol, booth, Vector3.ZERO, {"ink": 0.74}, 8)
			_box(Vector3(0.012, 0.045, 0.012), Vector3(ax, ay + 0.078, az), Color(0.26, 0.18, 0.10), booth, Vector3.ZERO, {"ink": 0.7})
	# 麻袋（束口圆鼓麻袋，叠两个）+ 陶罐（细颈 + 口沿 + 把手）+ 干酪轮
	var sy0: float = 1.16
	_sphere_p(Vector3(0.21, 0.25, 0.18), Vector3(w * 0.33, sy0, -d * 0.27), CAPITAL_LINEN.darkened(0.14), booth, Vector3.ZERO, {"ink": 0.78}, 10)
	_cylinder_p(0.035, 0.085, 0.12, Vector3(w * 0.33, sy0 + 0.26, -d * 0.27), CAPITAL_LINEN.darkened(0.2), booth, Vector3.ZERO, {"ink": 0.78}, 8)
	_torus_p(0.06, 0.085, Vector3(w * 0.33, sy0 + 0.22, -d * 0.27), Color(0.42, 0.34, 0.22), booth, Vector3.ZERO, {"ink": 0.78})
	_sphere_p(Vector3(0.17, 0.19, 0.15), Vector3(w * 0.33 - 0.06, sy0 + 0.46, -d * 0.28), CAPITAL_LINEN.darkened(0.22), booth, Vector3.ZERO, {"ink": 0.78}, 10)
	_cylinder_p(0.03, 0.07, 0.09, Vector3(w * 0.33 - 0.06, sy0 + 0.66, -d * 0.28), CAPITAL_LINEN.darkened(0.26), booth, Vector3.ZERO, {"ink": 0.78}, 8)
	_cylinder_p(0.095, 0.105, 0.24, Vector3(-w * 0.36, 1.08, -d * 0.24), Color(0.48, 0.28, 0.17), booth, Vector3.ZERO, {"ink": 0.78}, 10)
	_cylinder_p(0.045, 0.06, 0.08, Vector3(-w * 0.36, 1.24, -d * 0.24), Color(0.44, 0.25, 0.15), booth, Vector3.ZERO, {"ink": 0.78}, 8)
	_torus_p(0.045, 0.075, Vector3(-w * 0.36, 1.28, -d * 0.24), Color(0.44, 0.25, 0.15), booth, Vector3.ZERO, {"ink": 0.78}, Vector3(1, 1, 0.7))
	_torus_p(0.075, 0.115, Vector3(-w * 0.36 + 0.115, 1.14, -d * 0.24), Color(0.44, 0.25, 0.15), booth, Vector3(0.0, 0.0, PI * 0.5), {"ink": 0.78}, Vector3(0.7, 1.0, 1.0))
	_cylinder_p(0.125, 0.13, 0.085, Vector3(-w * 0.12, 1.00, d * 0.03), Color(0.82, 0.72, 0.44), booth, Vector3.ZERO, {"ink": 0.76}, 12)
	# 后架（布棚下挂/架一层木板，摆陶罐和布卷）
	_box(Vector3(w * 0.72, 0.055, 0.24), Vector3(0.0, 1.42, -d * 0.40), wood, booth, Vector3.ZERO, {"ink": 0.82})
	for jx in [-0.22, 0.04]:
		_cylinder_p(0.055, 0.065, 0.19, Vector3(jx * w * 0.5, 1.54, -d * 0.40), Color(0.46, 0.32, 0.20), booth, Vector3.ZERO, {"ink": 0.78}, 8)
	_box(Vector3(0.34, 0.11, 0.16), Vector3(w * 0.20, 1.51, -d * 0.40), trim_col, booth, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(0.32, 0.10, 0.15), Vector3(w * 0.20, 1.61, -d * 0.40), cloth_col, booth, Vector3.ZERO, {"ink": 0.78})
	# 悬挂木招牌（两截铁链 + 木框厚板 + 四角铆钉 + 图案：面包 / 水果 / 武器 / 杂货）
	for hx in [-0.18, 0.18]:
		_torus_p(0.026, 0.05, Vector3(hx, 2.04, 0.0), CAPITAL_IRON, booth, Vector3(0.0, PI * 0.5, 0.0), {"ink": 0.78}, Vector3(0.9, 1.2, 0.9))
		_box(Vector3(0.04, 0.12, 0.04), Vector3(hx, 1.93, 0.0), CAPITAL_IRON, booth, Vector3.ZERO, {"ink": 0.78})
	_box(Vector3(0.56, 0.4, 0.07), Vector3(0.0, 1.75, 0.0), wood_dk, booth, Vector3.ZERO, {"ink": 0.84})
	_box(Vector3(0.61, 0.055, 0.09), Vector3(0.0, 1.975, 0.0), CAPITAL_WOOD, booth, Vector3.ZERO, {"ink": 0.82})
	_box(Vector3(0.61, 0.055, 0.09), Vector3(0.0, 1.525, 0.0), CAPITAL_WOOD, booth, Vector3.ZERO, {"ink": 0.82})
	for rx in [-0.255, 0.255]:
		_box(Vector3(0.05, 0.42, 0.085), Vector3(rx, 1.75, 0.0), CAPITAL_WOOD, booth, Vector3.ZERO, {"ink": 0.82})
		for ry2 in [-0.17, 0.17]:
			_sphere_p(Vector3(0.022, 0.022, 0.02), Vector3(rx, 1.75 + ry2, 0.045), CAPITAL_IRON, booth, Vector3.ZERO, {"ink": 0.74}, 6)
	match kind:
		"bread":
			_sphere_p(Vector3(0.15, 0.075, 0.03), Vector3(0.0, 1.74, 0.058), Color(0.78, 0.58, 0.32), booth, Vector3.ZERO, {"ink": 0.7}, 10)
			_sphere_p(Vector3(0.12, 0.06, 0.03), Vector3(0.0, 1.85, 0.058), Color(0.82, 0.64, 0.38), booth, Vector3.ZERO, {"ink": 0.7}, 10)
		"fruit":
			var fcols: Array = [Color(0.74, 0.2, 0.16), Color(0.82, 0.64, 0.22), Color(0.42, 0.58, 0.24)]
			for i in 3:
				var fx: float = [-0.15, 0.0, 0.15][i]
				_sphere_p(Vector3(0.065, 0.065, 0.03), Vector3(fx, 1.75 + (0.04 if i == 1 else 0.0), 0.058), fcols[i], booth, Vector3.ZERO, {"ink": 0.7}, 8)
		"arms":
			_box(Vector3(0.055, 0.27, 0.045), Vector3(0.0, 1.80, 0.058), Color(0.64, 0.65, 0.68), booth, Vector3.ZERO, {"ink": 0.66})
			_box(Vector3(0.21, 0.05, 0.045), Vector3(0.0, 1.70, 0.058), _theme["gold"] * 0.7, booth, Vector3.ZERO, {"ink": 0.66})
			_box(Vector3(0.05, 0.12, 0.045), Vector3(0.0, 1.62, 0.058), Color(0.4, 0.25, 0.14), booth, Vector3.ZERO, {"ink": 0.66})
		_:
			_box(Vector3(0.17, 0.2, 0.05), Vector3(-0.09, 1.72, 0.058), Color(0.5, 0.3, 0.18), booth, Vector3.ZERO, {"ink": 0.72})
			_cylinder_p(0.055, 0.06, 0.16, Vector3(0.14, 1.73, 0.06), Color(0.60, 0.52, 0.36), booth, Vector3.ZERO, {"ink": 0.7}, 8)
	_add_obstacle(x, z, maxf(w, d) * 0.55)
	return booth


## 中世纪节庆彩旗：下垂的麻绳 + 三角褪色呢布小旗（靛蓝 / 赭黄 / 酒红 / 原色亚麻）
func _town_bunting(z: float, y: float = 4.05, width: float = 7.4, accent: Color = CAPITAL_INDIGO) -> void:
	var rope_col: Color = Color(0.32, 0.26, 0.18)
	var sag: float = 0.24
	var segs: int = 8
	var prev := Vector3(-width * 0.5, y, z)
	for si in segs:
		var t1: float = float(si + 1) / float(segs)
		var nx: float = -width * 0.5 + width * t1
		var ny: float = y - sag * (1.0 - pow(2.0 * t1 - 1.0, 2.0))
		var cur := Vector3(nx, ny, z)
		var mid: Vector3 = (prev + cur) * 0.5
		var dvec: Vector3 = cur - prev
		var seg_len: float = dvec.length()
		var rope: MeshInstance3D = _box(Vector3(seg_len + 0.03, 0.05, 0.05), mid, rope_col, null, Vector3.ZERO, {"ink": 0.74, "no_shadow": true})
		rope.rotation.z = atan2(dvec.y, dvec.x)
		prev = cur
	# 两端挂点木桩 + 铁环
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.09, 0.26, 0.09), Vector3(sx * width * 0.5, y + 0.06, z), CAPITAL_IRON, null, Vector3.ZERO, {"ink": 0.78, "no_shadow": true})
	# 三角旗：沿绳弧排布，略微歪斜、长短交错
	var cols: Array = [accent, CAPITAL_OCHRE, CAPITAL_WINE, CAPITAL_LINEN]
	var count: int = maxi(9, int(width / 0.78))
	for i in count:
		var t: float = float(i + 1) / float(count + 1)
		var px: float = -width * 0.5 + width * t
		var py: float = y - sag * (1.0 - pow(2.0 * t - 1.0, 2.0)) - 0.015
		var c: Color = cols[i % 4]
		var fh: float = 0.36 + 0.05 * float((i * 3) % 3) / 2.0
		var flag: MeshInstance3D = _tri_pennant(0.36, fh, c, Vector3(px, py, z + 0.03), null, 0.0, {"ink": 0.74, "no_shadow": true})
		flag.rotation.z = 0.06 * sin(float(i) * 2.1)


## 王国大层·回廊：王都石板大街——两侧两排半木构民宅（茅草 / 旧木瓦 / 旧石板 / 旧陶瓦屋顶，亮窗）、第二排远景屋顶、角楼、8 盏木柱挂灯、三串褪色布彩旗
func _build_capital_street() -> void:
	var creams: Array = [CAPITAL_CREAM, CAPITAL_CREAM2, CAPITAL_CREAM3]
	var roofs: Array = [CAPITAL_SLATE, CAPITAL_THATCH, CAPITAL_TERRA, CAPITAL_SHINGLE, CAPITAL_SLATE]
	var heights: Array = [3.2, 3.9, 3.4, 3.7, 3.1]
	var dim_wall: Color = Color(0.38, 0.34, 0.30)
	for side in [-1.0, 1.0]:
		var rot: float = PI * 0.5 * (-side)
		var flip: int = 1 if side > 0.0 else 0
		for i in 5:
			var hz: float = -8.3 + 4.15 * i
			var rc: Color = roofs[(i + flip) % 5]
			var cw: Color = creams[(i + flip) % 3]
			_town_house(side * 8.9, hz, rot, 3.9, float(heights[i]), 3.0, rc, cw)
		# 第二排远景屋顶（压暗、加高，给大街拉出都城纵深）
		_town_house(side * 13.6, -6.0, rot, 4.2, 5.2, 3.0, CAPITAL_SLATE * 0.72, dim_wall, {"no_chimney": true})
		_town_house(side * 13.8, 1.0, rot, 4.4, 4.6, 3.0, CAPITAL_TERRA * 0.72, dim_wall, {"no_chimney": true})
		_town_house(side * 13.6, 8.0, rot, 4.2, 5.6, 3.0, CAPITAL_SHINGLE * 0.8, dim_wall, {"no_chimney": true})
		_town_tower(side * 17.6, -2.6, 2.0, 6.2, 2.8, CAPITAL_SLATE * 0.8, {"tone": Color(0.78, 0.78, 0.82)})
		# 木柱挂灯（4 盏/侧，与墙边石柱错开）
		for lz in [-6.9, -2.4, 2.4, 6.9]:
			var lyaw: float = 0.0 if side < 0.0 else PI
			_town_lamp(side * 2.95, float(lz), lyaw, 0.92, 5.6)
	# 横跨街道的褪色布彩旗
	_town_bunting(-6.6, 4.25, 13.0)
	_town_bunting(0.0, 4.25, 13.0)
	_town_bunting(6.6, 4.25, 13.0)


## 王国大层·战斗房：王都集市广场——北墙前一排王都民宅（土墙 + 茅草/陶瓦/石板/木瓦顶错开）、石砌水井（北门开着时让出门洞）、木柱挂灯、前景面包摊 / 果子摊
func _dress_capital_battle() -> void:
	_town_house(-13.6, -8.35, 0.0, 4.6, 3.0, 2.2, CAPITAL_THATCH, CAPITAL_CREAM, {"obstacle": true})
	_town_house(-8.5, -8.40, 0.0, 4.0, 3.35, 2.1, CAPITAL_TERRA, CAPITAL_CREAM2, {"obstacle": true})
	_town_house(8.5, -8.40, 0.0, 4.0, 3.05, 2.1, CAPITAL_SLATE, CAPITAL_CREAM3, {"obstacle": true})
	_town_house(13.6, -8.35, 0.0, 4.6, 3.45, 2.2, CAPITAL_SHINGLE, CAPITAL_CREAM2, {"obstacle": true})
	# 广场石井（北门开着时让出门洞通道）
	if not _has_north:
		_town_well(0.0, -7.1, 1.0)
	# 木柱挂灯
	_town_lamp(-11.6, 1.4, 0.0, 1.0, 5.8, true)
	_town_lamp(11.6, 1.4, PI, 1.0, 5.8, true)
	_town_lamp(-6.9, 3.0, 0.0, 0.9, 5.4, true)
	_town_lamp(6.9, 3.0, PI, 0.9, 5.4, true)
	# 前景市集摊（原木架 + 亚麻布棚，木牌图案招牌）
	_town_booth(-12.4, 4.8, 0.14, 2.8, 1.5, CAPITAL_LINEN, CAPITAL_WINE, "bread")
	_town_booth(12.4, 4.8, -0.14, 2.8, 1.5, CAPITAL_OCHRE, CAPITAL_WINE, "fruit")
	# 广场两侧的建城骑士王石像（王都地标）
	_town_statue(-15.9, 0.2, 0.30, 1.0)
	_town_statue(15.9, 0.2, -0.30, 1.0)


## 王国大层·宝箱房：王都金库大厅——皇家蓝金旗、礼毯两侧木柱挂灯、前景杂货摊 / 果子摊
func _dress_capital_treasure() -> void:
	var btone: Color = Color(0.84, 0.78, 0.72)
	_place("banner_blue", Vector3(-4.0, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.05, 1.05, 1.0), btone, {"ink": 0.85, "no_count": true})
	_place("banner_blue", Vector3(4.0, 0.62, WALL_NZ + 0.52), 0.0, Vector3(1.05, 1.05, 1.0), btone, {"ink": 0.85, "no_count": true})
	_town_lamp(-4.3, 2.2, 0.0, 0.9, 5.4, true)
	_town_lamp(4.3, 2.2, PI, 0.9, 5.4, true)
	_town_booth(-12.6, 4.9, 0.15, 2.8, 1.4, CAPITAL_LINEN, CAPITAL_INDIGO, "wares")
	_town_booth(12.6, 4.9, -0.15, 2.8, 1.4, CAPITAL_OCHRE, CAPITAL_WINE, "fruit")
	_town_statue(-15.8, 0.6, 0.28, 0.95)
	_town_statue(15.8, 0.6, -0.28, 0.95)


## 王国大层·商店房：王都集市广场——「王都集市」主摊 + 亚麻棚面包摊 / 赭黄棚果子摊 + 4 盏木柱挂灯
func _dress_capital_shop() -> void:
	_town_booth(-12.9, -4.5, 0.12, 2.8, 1.5, CAPITAL_LINEN, CAPITAL_WINE, "bread")
	_town_booth(12.0, 4.9, -0.14, 2.8, 1.5, CAPITAL_OCHRE, CAPITAL_INDIGO, "fruit")
	_town_lamp(-9.8, 5.4, 0.0, 0.95, 5.6, true)
	_town_lamp(8.4, 5.8, PI, 0.9, 5.4, true)
	_town_lamp(-4.4, 3.6, 0.0, 0.85, 5.2, true)
	_town_lamp(4.4, 3.6, PI, 0.85, 5.2, true)


## 王国大层·BOSS 房：王宫中世纪城门——巨门两侧四座石砌圆塔（城垛 + 暗铜箍 + 旧瓦锥顶）、北墙顶城垛、木柱挂灯、前景特产摊 / 铁匠摊
func _dress_capital_boss() -> void:
	var stone: Color = _tint(_theme["stone"]) * 0.84
	# 王宫大门两侧圆塔（贴近镜头的两座大塔 + 外侧两座小塔）
	_town_tower(-10.7, -8.4, 1.85, 3.75, 1.85, CAPITAL_SLATE)
	_town_tower(10.7, -8.4, 1.85, 3.75, 1.85, CAPITAL_SLATE)
	_town_tower(-15.7, -8.9, 1.25, 3.0, 1.45, CAPITAL_SHINGLE, {"tone": Color(0.86, 0.86, 0.9)})
	_town_tower(15.7, -8.9, 1.25, 3.0, 1.45, CAPITAL_SHINGLE, {"tone": Color(0.86, 0.86, 0.9)})
	# 北墙顶的城垛（跳过中央巨门与塔楼）
	var wall_top: float = 4.56
	for i in 21:
		var x: float = -16.0 + float(i) * 1.6
		if absf(x) < 3.4:
			continue
		if absf(absf(x) - 10.7) < 2.0 or absf(absf(x) - 15.7) < 1.4:
			continue
		_box(Vector3(0.95, 0.62, 0.66), Vector3(x, wall_top + 0.24, WALL_NZ), stone, null, Vector3.ZERO, {"ink": 0.86})
	# 王宫门前木柱挂灯
	_town_lamp(-5.8, 1.4, 0.0, 1.0, 5.8, true)
	_town_lamp(5.8, 1.4, PI, 1.0, 5.8, true)
	_town_lamp(-9.6, 5.2, 0.0, 0.9, 5.4, true)
	_town_lamp(9.6, 5.2, PI, 0.9, 5.4, true)
	# 前景两侧市集摊
	_town_booth(-12.9, 5.0, 0.18, 2.8, 1.4, CAPITAL_LINEN, CAPITAL_WINE, "wares")
	_town_booth(12.9, 5.0, -0.18, 2.8, 1.4, CAPITAL_OCHRE, CAPITAL_INDIGO, "arms")
	_town_statue(-16.2, 0.4, 0.26, 1.0, Color(0.92, 0.92, 0.96))
	_town_statue(16.2, 0.4, -0.26, 1.0, Color(0.92, 0.92, 0.96))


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
	# 整块程序化手绘石板地：Voronoi 多边形石板 + 墨线石缝 + 倒角高光（不再用低清贴图地砖）
	_paving_plane(Vector2(38.6, 20.8), Vector3(0.0, 0.0, 0.0), _paving_base_col(), _paving_theme_opts(0.86))
	# 中央拼花：更小的石板 + 石框压边（战斗/起点 12×8m，BOSS 房 16×11m）
	if room_type == "battle" or room_type == "start":
		_paving_inlay(Vector2(12.0, 8.0), Vector2(0.0, 0.0), 0.56, _paving_base_col() * Color(1.06, 1.06, 1.08))
	elif room_type == "boss":
		_paving_inlay(Vector2(16.0, 11.0), Vector2(0.0, -0.4), 0.58, _paving_base_col() * Color(0.88, 0.85, 0.94))
	elif room_type == "shop":
		# 集市广场：中央一圈浅色小石板摆摊区，划出集市范围
		_paving_inlay(Vector2(11.0, 7.0), Vector2(0.0, 0.4), 0.50, _paving_base_col() * Color(1.12, 1.06, 0.96))
	elif room_type == "treasure":
		_paving_inlay(Vector2(9.0, 12.0), Vector2(0.0, 1.2), 0.52, _paving_base_col() * Color(1.10, 1.03, 0.94))


## 5 大层各自的石板地绝对配色（低饱和天然石材，避免直接乘主题地板色导致过饱和）
func _paving_palette() -> Dictionary:
	match theme_id:
		"elf":
			return {"base": Color(0.30, 0.40, 0.25), "stone_b": Color(0.36, 0.38, 0.29),
				"grout": Color(0.028, 0.042, 0.028), "moss": 0.58, "moss_color": Color(0.19, 0.32, 0.15),
				"ember": 0.0, "ember_color": Color(1.0, 0.45, 0.16)}
		"dwarf":
			return {"base": Color(0.43, 0.35, 0.27), "stone_b": Color(0.50, 0.42, 0.32),
				"grout": Color(0.055, 0.038, 0.028), "moss": 0.0, "moss_color": Color(0.22, 0.34, 0.24),
				"ember": 0.09, "ember_color": Color(1.0, 0.45, 0.16)}
		"witch":
			return {"base": Color(0.32, 0.30, 0.40), "stone_b": Color(0.40, 0.37, 0.42),
				"grout": Color(0.038, 0.028, 0.060), "moss": 0.12, "moss_color": Color(0.22, 0.34, 0.24),
				"ember": 0.12, "ember_color": Color(0.70, 0.42, 1.0)}
		"demon":
			return {"base": Color(0.31, 0.255, 0.245), "stone_b": Color(0.38, 0.30, 0.27),
				"grout": Color(0.030, 0.018, 0.022), "moss": 0.0, "moss_color": Color(0.22, 0.34, 0.24),
				"ember": 0.34, "ember_color": Color(1.0, 0.34, 0.12)}
		_:
			return {"base": Color(0.36, 0.375, 0.425), "stone_b": Color(0.44, 0.42, 0.37),
				"grout": Color(0.035, 0.038, 0.055), "moss": 0.04, "moss_color": Color(0.22, 0.34, 0.24),
				"ember": 0.0, "ember_color": Color(1.0, 0.45, 0.16)}


func _paving_base_col() -> Color:
	var c: Color = _paving_palette()["base"]
	if room_type == "shop":
		c = c * Color(1.03, 1.0, 0.94)
	elif room_type == "boss":
		c = c * 0.88
	return c


## 按大层给石板着色器配参：苔藓 / 裂隙余烬 / 冷暖石色
func _paving_theme_opts(stone_size: float = 0.86) -> Dictionary:
	var p: Dictionary = _paving_palette()
	return {"stone_size": stone_size, "brightness": 1.0, "shade_floor": 0.64,
		"stone_b": p["stone_b"], "grout": p["grout"], "moss": p["moss"], "moss_color": p["moss_color"],
		"ember": p["ember"], "ember_color": p["ember_color"]}


func _paving_mat(col: Color, opts: Dictionary) -> ShaderMaterial:
	var stone_b: Color = opts.get("stone_b", col.lerp(Color(0.78, 0.72, 0.62), 0.34))
	var key: String = "paving|%s|%s|%s|%s|%s|%s|%s|%s" % [col.to_html(false), stone_b.to_html(false),
		Color(opts.get("grout", Color(0.055, 0.06, 0.095))).to_html(false),
		str(opts.get("stone_size", 0.94)), str(opts.get("moss", 0.0)), str(opts.get("ember", 0.0)),
		str(opts.get("brightness", 1.1)), Color(opts.get("moss_color", Color(0.25, 0.40, 0.22))).to_html(false) + "|" + Color(opts.get("ember_color", Color(1.0, 0.42, 0.14))).to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var sm := ShaderMaterial.new()
	sm.shader = PAVING_SHADER
	sm.set_shader_parameter("stone_color", col)
	sm.set_shader_parameter("stone_color_b", stone_b)
	sm.set_shader_parameter("grout_color", opts.get("grout", Color(0.055, 0.06, 0.095)))
	sm.set_shader_parameter("moss_color", opts.get("moss_color", Color(0.25, 0.40, 0.22)))
	sm.set_shader_parameter("ember_color", opts.get("ember_color", Color(1.0, 0.42, 0.14)))
	sm.set_shader_parameter("stone_size", float(opts.get("stone_size", 0.94)))
	sm.set_shader_parameter("grout", float(opts.get("grout_w", 0.026)))
	sm.set_shader_parameter("moss", float(opts.get("moss", 0.0)))
	sm.set_shader_parameter("ember", float(opts.get("ember", 0.0)))
	sm.set_shader_parameter("brightness", float(opts.get("brightness", 1.1)))
	sm.set_shader_parameter("shade_floor", float(opts.get("shade_floor", 0.64)))
	_mat_cache[key] = sm
	return sm


func _paving_plane(size: Vector2, pos: Vector3, col: Color, opts: Dictionary) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = 0
	pm.subdivide_depth = 0
	mi.mesh = pm
	mi.material_override = _paving_mat(col, opts)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)
	return mi


## 中央拼花：小块石板平面（抬高 6mm 防闪面）+ 一圈石框压边
func _paving_inlay(size: Vector2, center: Vector2, stone_size: float, col: Color) -> void:
	var o: Dictionary = _paving_theme_opts(stone_size)
	o["brightness"] = 0.98
	o["grout_w"] = 0.022
	_paving_plane(Vector2(size.x, size.y), Vector3(center.x, 0.007, center.y), col, o)
	var frame_col: Color = _theme["stone"] * 0.60
	var t: float = 0.16
	var y: float = 0.02
	_box(Vector3(size.x + 0.3, 0.034, t), Vector3(center.x, y, center.y - size.y * 0.5 - t * 0.5), frame_col, null, Vector3.ZERO, {"ink": 0.62, "no_shadow": true})
	_box(Vector3(size.x + 0.3, 0.034, t), Vector3(center.x, y, center.y + size.y * 0.5 + t * 0.5), frame_col, null, Vector3.ZERO, {"ink": 0.62, "no_shadow": true})
	_box(Vector3(t, 0.034, size.y), Vector3(center.x - size.x * 0.5 - t * 0.5, y, center.y), frame_col, null, Vector3.ZERO, {"ink": 0.62, "no_shadow": true})
	_box(Vector3(t, 0.034, size.y), Vector3(center.x + size.x * 0.5 + t * 0.5, y, center.y), frame_col, null, Vector3.ZERO, {"ink": 0.62, "no_shadow": true})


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
	if theme_id == "kingdom":
		# 中世纪王都：主摊也用暗酒红 + 原色亚麻的旧布篷，不要现代感的亮红白条纹
		accent = CAPITAL_WINE
		cream = CAPITAL_LINEN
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