extends Node3D
## 主流程（2.5D）：一局肉鸽从开始到结束的完整循环
## 3D 场景 + 倾斜向下的斜俯视相机；角色/敌人是朝向相机的 Sprite3D 精灵，
## 移动与判定都在 XZ 水平面上（y = 0 为地面）。
##
## 局内结构（C 关卡）：
##   开局五选一武器 → 每个「小层」是一张以撒式网格地图（5~8 间房，右上角小地图）
##   → 起点房出发，清空战斗房后门开启，走近门切到相邻房间
##   → 商店房花金币买强化、宝箱房拾取金币
##   → 走到最深处 BOSS 房：第 1、2 小层是小BOSS，第 3 小层是大BOSS
##   → 打完 BOSS 三选一海克斯（蓝/紫/金三档，每格可刷新一次）→ 进入下一小层；打完第 5 大层的大BOSS 即为通关
## 5 个大层（暂定）：王国 → 精灵之森 → 矮人国 → 女巫谷 → 魔王城

const PlayerScene := preload("res://scenes/player.tscn")
const EnemyScene := preload("res://scenes/enemy.tscn")
const SlashScene := preload("res://scenes/slash.tscn")
const PlayerProjectileScene := preload("res://scenes/player_projectile.tscn")
const AoeBurstScene := preload("res://scenes/aoe_burst.tscn")
const EnemyScript := preload("res://scripts/enemy.gd")
const Hexes := preload("res://scripts/hexes.gd")
const Weapons := preload("res://scripts/weapons.gd")
const Fx := preload("res://scripts/fx.gd")
const WorldData := preload("res://scripts/world_data.gd")
const Dungeon := preload("res://scripts/dungeon.gd")
const SaveData := preload("res://scripts/save_data.gd")
const Economy := preload("res://scripts/economy.gd")
const RoomProps := preload("res://scripts/room_props.gd")
const VIGNETTE_SHADER := preload("res://assets/shaders/vignette.gdshader")
const BACKDROP_SHADER := preload("res://assets/shaders/handdrawn_backdrop.gdshader")
const PLAYER_TEX := preload("res://assets/sprites/player.png")
const ROCK_TEX := preload("res://assets/sprites/rock.png")
const SHADOW_TEX := preload("res://assets/sprites/shadow.png")
const DOOR_TEX := preload("res://assets/sprites/door.png")
const RING_TEX := preload("res://assets/sprites/ring.png")

# ---------- 局内场景背景板（5 大层 × 4 房型 = 20 张手绘场景图） ----------
const BACKDROP_DIR := "res://assets/backgrounds/"
const VIEW_W := 1280.0
const VIEW_H := 720.0
const BACKDROP_DIST := 40.0      # 背景板挂在相机前方多远（要大于场景里所有物体的距离）
# 2D 手绘底图按 1:1 铺满全屏（1920×1080 源图缩到 1280×720 显示，不放大拉伸，墨线才清晰不糊）；
# 地面之上再叠一层手绘立牌式 3D 布景（柱子/火盆/宝箱/摊位/BOSS 巨门），
# 近大远小 + 真实遮挡 + 镜头跟随视差 + 暗角，制造真正的纵深与 3D 感，见 scripts/room_props.gd。
# 战斗 / 宝箱 / 商店房用同一张大层战斗房手绘图当底图（整张原画就是一个完整房间，地面线对齐可走区域），
# 宝箱房、商店房各自的不同主视觉由按主角 2.35m 校准的手绘立牌承担（原画里的宝箱/摊主画得太大，
# 和主角站一起比例失调，所以不再整张铺到屏幕上；20 张母版仍保留在 assets/backgrounds/ 作设定图）。
# BOSS 房用大层 BOSS 房手绘图（本身是远景巨门/祭坛，没有近景人物，比例没问题）+ 手绘 BOSS 巨门立牌。
const BACKDROP_LAYOUT := {
	"battle": {"scale": 1.0, "top": 0.0},
	"treasure": {"scale": 1.0, "top": 0.0},
	"shop": {"scale": 1.0, "top": 0.0},
	"boss": {"scale": 1.0, "top": 0.0},
}

# 房间氛围染色（乘在 2D 底图上，让宝箱房/商店房和战斗房有色调区别）
const BACKDROP_TINT := {
	"start": Color(1.0, 1.0, 1.0),
	"battle": Color(1.0, 1.0, 1.0),
	"treasure": Color(1.0, 0.95, 0.84),
	"shop": Color(0.92, 0.96, 1.0),
	"boss": Color(1.0, 1.0, 1.0),
}

enum State { WEAPON_SELECT, PLAYING, REWARD, GAME_OVER }

# ---------- 场地尺寸（单位：米） ----------
# 房间从 28×15 放大到 36×19（宽 +29%、深 +27%、面积 +63%），相机等比拉远保持同样的画面覆盖率，主角约 80px 高
const ARENA := Rect2(-18.0, -9.5, 36.0, 19.0)  # XZ 平面上可活动的矩形（x, z）
const WALL_THICKNESS := 0.8
const WALL_HEIGHT := 2.4
const ROCK_RADIUS := 0.55
const PLAYER_SPRITE_H := 2.35
const ROCK_SPRITE_H := 1.55
const DOOR_SPRITE_H := 2.25

# 四面门的位置（贴在对应墙的内侧）与「从某方向的门进入新房间后玩家的站位」
const DOOR_POS := {
	"N": Vector3(0.0, 0.0, -9.0),
	"S": Vector3(0.0, 0.0, 9.0),
	"W": Vector3(-15.0, 0.0, 0.0),
	"E": Vector3(15.0, 0.0, 0.0),
}
const DOOR_ENTER_POS := {
	"N": Vector3(0.0, 0.0, 6.8),
	"S": Vector3(0.0, 0.0, -6.8),
	"W": Vector3(12.0, 0.0, 0.0),
	"E": Vector3(-12.0, 0.0, 0.0),
}
const DOOR_TRIGGER_DIST := 1.25   # 清空房间后，走到离门多近就切换房间

# ---------- 房间之间的 3D 回廊（不再直接传送：走出门 → 沿主题回廊自动走到尽头 → 进入下一间房） ----------
const CORRIDOR_START := Vector3(0.0, 0.0, 6.2)     # 进入回廊时主角站位（靠近入口）
const CORRIDOR_END_Z := -6.6                       # 走到这条线就进入下一间房
const CORRIDOR_WALK_SPEED := 6.6                   # 回廊里自动前进速度（米/秒，约 2 秒走完）
const PICKUP_DIST := 1.2          # 宝箱结晶 / 商店商品的交互距离

# 镜头轻微跟随主角，让近景布景相对 2D 底图产生视差（底图挂在相机上保持全屏不动）
const CAM_FOLLOW_X := 0.95
const CAM_FOLLOW_Z := 0.45

var state: int = State.WEAPON_SELECT
var floor_num: int = 1            # 全局层号 1~15（大层 = (floor_num-1)/3+1，小层 = (floor_num-1)%3+1）
var kills: int = 0
var coins: int = 0
var player = null

# ---------- 关卡：当前小层的地图与所在房间 ----------
var dungeon = null                # Dungeon（dungeon.gd）
var current_cell: Vector2i = Vector2i.ZERO
var _room_root: Node3D = null     # 当前房间里的门、宝箱结晶、商店商品
var _doors: Dictionary = {}       # 方向名 -> {"sprite", "label", "mat"}
var _corridor_active: bool = false   # 是否正在走廊里（房间布景被回廊替换）
var _corridor_dir: String = ""          # 从哪扇门出去（进下一间房时决定站位）
var _corridor_next: Vector2i = Vector2i.ZERO  # 走廊尽头要进的房间
var _shop_msg_cd: float = 0.0

var _enemies_alive: int = 0
# 海克斯三选一（D 部分）：当前展示的 3 个海克斯字典 + 每格是否已经刷新过
var _reward_hexes: Array[Dictionary] = []
var _reward_refreshed: Array[bool] = []
var _run_banked: bool = false      # 本局金币是否已经存入营地（防止重复结算）
var coin_sources: Dictionary = {"kill": 0, "clear": 0, "treasure": 0, "first_clear": 0, "victory": 0}   # 本局金币来源明细（F 部分）
var coins_spent: int = 0           # 本局在商店房花掉的金币

# 镜头
var _cam_base: Vector3 = Vector3(0.0, 21.2, 13.24)
var _cam_follow: Vector3 = Vector3.ZERO      # 镜头跟随主角的平滑偏移（做视差）
var _shake_amount: float = 0.0
var _shake_dur: float = 0.22
var _shake_t: float = 0.0

# 手绘场景背景板
var _backdrop: MeshInstance3D = null          # 挂在相机下的背景大平面
var _backdrop_mat: ShaderMaterial = null
var _backdrop_cache: Dictionary = {}          # 贴图路径 -> Texture2D（加载过一次就缓存）
var _wall_visuals: Array = []                 # 墙体网格 + 墙顶压边（换背景板时隐藏，碰撞体保留）
var _backdrop_path_now: String = ""           # 当前显示的背景图路径（空 = 没加载到，退回 3D 地砖+墙体）
var _props = null                             # RoomProps：当前房间的手绘立牌布景（柱子/火盆/宝箱/摊位/BOSS 巨门）
var _vignette_layer: CanvasLayer = null       # 屏幕暗角（在 3D 之上、HUD 之下）

@onready var camera: Camera3D = $Camera
@onready var sun: DirectionalLight3D = $Sun
@onready var floor_mesh: MeshInstance3D = $Floor
@onready var walls: Node3D = $Walls
@onready var obstacles: Node3D = $Obstacles
@onready var actors: Node3D = $Actors
@onready var enemies_root: Node3D = $Actors/Enemies
@onready var fx: Node3D = $FX
@onready var hud = $HUD


func _ready() -> void:
	randomize()
	SaveData.ensure_loaded()
	_setup_stage()
	_setup_vignette()
	_build_walls()
	_props = RoomProps.new()
	_props.name = "RoomProps"
	add_child(_props)
	move_child(_props, actors.get_index())   # 排在 Actors 之前渲染，避免地面光晕盖在角色身上
	_room_root = Node3D.new()
	_room_root.name = "Room"
	add_child(_room_root)
	hud.reward_chosen.connect(_on_reward_chosen)
	hud.reward_refresh_requested.connect(_on_reward_refresh)
	hud.restart_requested.connect(_show_weapon_select)
	hud.weapon_chosen.connect(_on_weapon_chosen)
	hud.back_to_hub_requested.connect(_back_to_hub)
	hud.pause_resume_requested.connect(_resume_from_pause)
	hud.pause_hub_requested.connect(_pause_back_to_hub)
	_show_weapon_select()


# ================================================================ 场景与相机

## 斜俯视相机（类似《哈迪斯》的倾斜俯视）与主光源
func _setup_stage() -> void:
	_cam_base = Vector3(0.0, 21.2, 13.24)
	_cam_follow = Vector3.ZERO
	camera.position = _cam_base
	camera.rotation_degrees = Vector3(-58.0, 0.0, 0.0)
	camera.fov = 46.0
	camera.current = true

	sun.rotation_degrees = Vector3(-50.0, -32.0, 0.0)
	sun.light_energy = 1.30
	sun.light_color = Color(1.0, 0.95, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_blur = 1.1
	# 环境光压暗一点，让火把 / 火盆 / 主题灯形成明暗对比，3D 体积感更明显
	var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color(0.60, 0.64, 0.78)
		we.environment.ambient_light_energy = 0.56
	_setup_backdrop()


## 屏幕暗角：压暗四角与上下边缘，收拢视线、突出手绘场景，位于 3D 画面之上、HUD 之下
func _setup_vignette() -> void:
	_vignette_layer = CanvasLayer.new()
	_vignette_layer.name = "Vignette"
	_vignette_layer.layer = 0
	add_child(_vignette_layer)
	var rect := ColorRect.new()
	rect.name = "VignetteRect"
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	rect.material = mat
	_vignette_layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 创建手绘场景背景板：一块挂在相机前 40m 的无光照大平面，始终铺满屏幕、不会被 3D 物体挡住
## 用 handdrawn_backdrop.gdshader：1:1 采样 + 轻度锐化/对比，避免底图发糊
func _setup_backdrop() -> void:
	var q := QuadMesh.new()
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = BACKDROP_SHADER
	q.material = _backdrop_mat
	_backdrop = MeshInstance3D.new()
	_backdrop.name = "SceneBackdrop"
	_backdrop.mesh = q
	_backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_backdrop.visible = false
	camera.add_child(_backdrop)


## 房型 → 用哪张 2D 手绘底图：
## 起点/战斗/宝箱/商店房都用大层战斗房底图（地面线最干净，能对上可走区域；房型差异交给 3D 建筑）
## BOSS 房用大层 BOSS 房底图（远景巨门/祭坛，没有近景人物，比例合适）
func backdrop_key_for(room_type: String) -> String:
	if room_type == Dungeon.TYPE_START or room_type == Dungeon.TYPE_BATTLE or room_type == Dungeon.TYPE_TREASURE or room_type == Dungeon.TYPE_SHOP:
		return "battle"
	return "boss"


## 房型氛围色（乘在 2D 底图上）
func backdrop_tint_for(room_type: String) -> Color:
	return BACKDROP_TINT.get(room_type, Color.WHITE)


## 某大层 + 某房型对应的 2D 手绘底图路径（例：res://assets/backgrounds/elf_battle.jpg）
func backdrop_path(theme_id: String, room_type: String) -> String:
	return "%s%s_%s.jpg" % [BACKDROP_DIR, theme_id, backdrop_key_for(room_type)]


## 切换当前房间的 3D 场景：统一的真 3D 模块化地牢（RoomDiorama）按大层配色 + 房型搭出
## 战斗 / 宝箱 / 商店 / BOSS 四种完全不同的房间；旧的 2D 手绘底图与地砖墙片隐藏不再显示
func _apply_room_backdrop(theme: Dictionary, room_type: String, has_north: bool = false, doors: Array = []) -> bool:
	_backdrop.visible = false
	_backdrop_path_now = ""
	floor_mesh.visible = false
	for v in _wall_visuals:
		if is_instance_valid(v):
			v.visible = false
	if _props != null:
		_props.visible = true
		_props.apply(String(theme["id"]), room_type, has_north, doors)
	if _vignette_layer != null:
		_vignette_layer.visible = true
	return true


func _load_backdrop_tex(path: String) -> Texture2D:
	if _backdrop_cache.has(path):
		return _backdrop_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var res = load(path)
	if res is Texture2D:
		_backdrop_cache[path] = res
		return res
	return null


## 把 1920×1080 原画按布局参数换算成相机前方的 3D 平面大小与位置
func _layout_backdrop(layout: Dictionary) -> void:
	var half_h: float = BACKDROP_DIST * tan(deg_to_rad(camera.fov * 0.5))
	var mpp: float = (half_h * 2.0) / VIEW_H                  # 屏幕 1 像素 = 相机平面多少米
	var sc: float = float(layout.get("scale", 1.0))
	var top_px: float = float(layout.get("top", 0.0))
	var img_w: float = VIEW_W * sc
	var img_h: float = VIEW_H * sc
	var q: QuadMesh = _backdrop.mesh
	q.size = Vector2(img_w * mpp, img_h * mpp)
	var center_px: float = top_px + img_h * 0.5             # 原画中心在屏幕上的 y（从顶部算）
	_backdrop.position = Vector3(0.0, half_h - center_px * mpp, -BACKDROP_DIST)


## 启用 / 关闭手绘背景：启用时隐藏 3D 地砖和墙体网格（碰撞体还在），关闭时恢复原样
func _set_backdrop_active(on: bool) -> void:
	_backdrop.visible = on
	floor_mesh.visible = not on
	for v in _wall_visuals:
		if is_instance_valid(v):
			v.visible = not on
	if _props != null:
		_props.visible = on
	if _vignette_layer != null:
		_vignette_layer.visible = on


## 镜头震动：被击中 / 大招 / 格挡时调用，amount 为最大偏移（米）
func shake_camera(amount: float) -> void:
	_shake_amount = maxf(_shake_amount, amount)
	_shake_dur = 0.22
	_shake_t = _shake_dur


func _process(delta: float) -> void:
	_shop_msg_cd = maxf(_shop_msg_cd - delta, 0.0)
	# 镜头轻微跟随主角（底图挂在相机上不动，3D 立牌会随距离产生前后视差）
	var follow_target := Vector3.ZERO
	if state == State.PLAYING and is_instance_valid(player) and player.alive and not _corridor_active:
		var nx: float = clampf(player.position.x / 15.5, -1.0, 1.0)
		var nz: float = clampf(player.position.z / 8.0, -1.0, 1.0)
		follow_target = Vector3(nx * CAM_FOLLOW_X, 0.0, nz * CAM_FOLLOW_Z)
	_cam_follow = _cam_follow.lerp(follow_target, 1.0 - exp(-4.2 * delta))
	var cam_off: Vector3 = _cam_follow
	if _shake_t > 0.0:
		_shake_t = maxf(_shake_t - delta, 0.0)
		var k: float = _shake_t / maxf(_shake_dur, 0.001)
		cam_off += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake_amount * k
		if _shake_t <= 0.001:
			_shake_amount = 0.0
	camera.position = _cam_base + cam_off


## 每物理帧检查：清空房间后走近门 → 切换房间；宝箱结晶 / 商店商品 → 靠近交互
func _physics_process(_delta: float) -> void:
	if state != State.PLAYING or dungeon == null:
		return
	if not is_instance_valid(player) or not player.alive:
		return
	# 0) 走廊中：主角自动向前走，走到尽头才真正进入下一间房
	if _corridor_active:
		if player.position.z <= CORRIDOR_END_Z:
			_finish_corridor()
		return
	var room: Dictionary = dungeon.room_at(current_cell)
	if room.is_empty():
		return
	var cleared: bool = room.get("cleared", true)

	# 1) 门：房间已清空（或本来就没有怪）才能通行 → 先进入主题回廊，而不是直接传送到下一间
	if cleared:
		for dir in _doors.keys():
			var dp: Vector3 = DOOR_POS[dir]
			if Vector2(player.position.x - dp.x, player.position.z - dp.z).length() < DOOR_TRIGGER_DIST:
				var next_cell: Vector2i = current_cell + Dungeon.DIRS[dir]
				if dungeon.rooms.has(next_cell):
					_start_corridor(dir, next_cell)
					return

	# 2) 宝箱结晶 / 商店商品
	for node in _room_root.get_children():
		if not is_instance_valid(node):
			continue
		if node.is_in_group("pickup"):
			var pt: Vector3 = node.position
			if Vector2(player.position.x - pt.x, player.position.z - pt.z).length() < PICKUP_DIST:
				_pickup_crystal(node)
		elif node.is_in_group("shop_item"):
			if bool(node.get_meta("sold")):
				continue
			var st: Vector3 = node.position
			if Vector2(player.position.x - st.x, player.position.z - st.z).length() < PICKUP_DIST:
				_try_buy(node)


# ================================================================ 开局选武器

## 回到「开局五选一」：清空场上所有东西，显示武器选择面板
func _show_weapon_select() -> void:
	_cancel_corridor()
	_free_player()
	_clear_children(enemies_root)
	_clear_children(obstacles)
	_clear_children(fx)
	_clear_children(_room_root)
	_doors.clear()
	dungeon = null
	current_cell = Vector2i.ZERO
	_reward_hexes.clear()
	_reward_refreshed.clear()
	state = State.WEAPON_SELECT
	_reset_coin_tracking()
	hud.hide_reward()
	hud.hide_game_over()
	hud.set_stage("余烬")
	hud.set_kills(0)
	hud.set_enemies(0)
	hud.set_coins(0)
	hud.set_prompt("")
	hud.set_map(null, Vector2i.ZERO)
	# 开局五选一武器时垫一张王国战斗房的场景图当背景
	_apply_room_backdrop(WorldData.theme_of(1), Dungeon.TYPE_BATTLE, false)
	hud.show_weapon_select(Weapons.list_for_select())


func _free_player() -> void:
	if is_instance_valid(player):
		player.remove_from_group("player")
		actors.remove_child(player)
		player.queue_free()
	player = null


func _on_weapon_chosen(id: String) -> void:
	if state != State.WEAPON_SELECT:
		return
	if not Weapons.is_unlocked(id):
		return
	hud.hide_weapon_select()
	start_run(id)


# ================================================================ 一局开始

func start_run(weapon_id: String = "sword") -> void:
	# 清掉上一局的玩家、敌人、岩石、房间物件、特效
	var old_player = player
	if is_instance_valid(old_player):
		old_player.remove_from_group("player")
		old_player.queue_free()
	_clear_children(enemies_root)
	_clear_children(obstacles)
	_clear_children(fx)
	_clear_children(_room_root)
	_doors.clear()

	floor_num = 1
	kills = 0
	coins = 0
	_run_banked = false
	_reset_coin_tracking()
	_reward_hexes.clear()
	_reward_refreshed.clear()
	state = State.PLAYING
	hud.hide_reward()
	hud.hide_game_over()
	hud.hide_weapon_select()
	hud.set_kills(0)
	hud.set_coins(0)
	hud.set_prompt("")

	player = PlayerScene.instantiate()
	player.position = Vector3.ZERO
	actors.add_child(player)
	player.equip_weapon(weapon_id)
	# 局外成长（E 部分）：把 NPC 成长的加成写进玩家属性（在武器基础数值之后）
	SaveData.apply_meta_bonuses(player)
	player.hp_changed.connect(hud.update_hp)
	player.mp_changed.connect(hud.update_mp)
	player.energy_changed.connect(hud.update_energy)
	player.died.connect(_on_player_died)
	player.attack_requested.connect(_on_player_attack)
	player.projectile_requested.connect(_on_projectile_requested)
	player.aoe_requested.connect(_on_aoe_requested)
	player.ultimate_requested.connect(_on_ultimate_requested)
	player.dash_started.connect(_on_player_dash)
	hud.set_weapon(Weapons.get_data(weapon_id))
	hud.update_hp(player.hp, player.max_hp)
	hud.update_mp(player.mp, player.max_mp)
	hud.update_energy(player.energy, player.MAX_ENERGY)

	_build_floor()


# ================================================================ 小层（房间地图）生成与切换

## 生成当前 floor_num 这一「小层」的房间地图，并进入起点房
func _build_floor() -> void:
	_cancel_corridor()
	var theme: Dictionary = WorldData.theme_of(floor_num)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	dungeon = Dungeon.new()
	dungeon.generate(WorldData.rooms_for(rng), rng)
	state = State.PLAYING

	var sub: int = WorldData.subfloor_of(floor_num)
	hud.set_stage("%s · 小层 %d/%d（总第 %d 层）" % [theme["name"], sub, WorldData.SUBFLOORS_PER_LAYER, floor_num])

	# 地面色调跟着大层主题走（偏亮一点，乘在地砖贴图上）
	var mat = floor_mesh.get_active_material(0)
	if mat is StandardMaterial3D:
		var tc: Color = theme["tint"]
		(mat as StandardMaterial3D).albedo_color = Color(tc.r * 0.62 + 0.38, tc.g * 0.62 + 0.38, tc.b * 0.62 + 0.38)

	_enter_room(dungeon.start_cell, "")


## 进入某个房间：清场 → 摆玩家 → 建门 → 按房间类型放内容 → 刷新小地图
func _enter_room(cell: Vector2i, from_dir: String) -> void:
	if not dungeon.rooms.has(cell):
		return
	if _corridor_active:
		_cancel_corridor()
	_room_root.visible = true
	current_cell = cell
	var room: Dictionary = dungeon.room_at(cell)
	room["visited"] = true

	_clear_children(enemies_root)
	_clear_children(obstacles)
	_clear_children(fx)
	_clear_children(_room_root)
	_doors.clear()
	_enemies_alive = 0

	# 玩家站位：从门进来就站在对面那扇门的内侧；第一次（起点房）站中间
	var ppos: Vector3 = Vector3.ZERO
	if from_dir != "":
		ppos = DOOR_ENTER_POS[from_dir]
	if is_instance_valid(player):
		player.position = ppos
		player.velocity = Vector3.ZERO

	var theme: Dictionary = WorldData.theme_of(floor_num)
	var rtype: String = room["type"]

	# 先放门（清空后真的能走），再换 2D 手绘底图 + 3D 建筑（3D 摊位需要知道北边有没有门）
	_build_doors()
	_apply_room_backdrop(theme, rtype, _doors.has("N"), _doors.keys())

	match rtype:
		Dungeon.TYPE_START:
			hud.set_enemies(0)
			hud.set_prompt("起点房 · 走进门上发光的门，前往相邻房间")
		Dungeon.TYPE_BATTLE:
			_spawn_rocks()
			_spawn_room_enemies(theme)
			if _enemies_alive > 0:
				hud.set_prompt("房门已封锁 · 清空房间里的敌人才能开门")
		Dungeon.TYPE_TREASURE:
			_spawn_treasure()
			hud.set_enemies(0)
			hud.set_prompt("宝箱房 · 走近余烬结晶拾取金币")
		Dungeon.TYPE_SHOP:
			_spawn_shop_items()
			hud.set_enemies(0)
			hud.set_prompt("商店房 · 走近商品即可花金币购买")
		Dungeon.TYPE_BOSS:
			_spawn_boss(theme)
	_update_doors()
	hud.set_map(dungeon, current_cell)


# ================================================================ 房间之间的主题回廊

## 走出门：隐藏当前房间（门/宝箱/商品），把布景换成当前大层的 3D 回廊，主角自动沿走廊向前走。
func _start_corridor(dir: String, next_cell: Vector2i) -> void:
	if _corridor_active or not is_instance_valid(player):
		return
	_corridor_active = true
	_corridor_dir = dir
	_corridor_next = next_cell
	var theme: Dictionary = WorldData.theme_of(floor_num)
	_room_root.visible = false
	_props.build_corridor(String(theme["id"]))
	player.position = CORRIDOR_START
	player.velocity = Vector3.ZERO
	player.set_auto_walk(true, Vector3(0.0, 0.0, -1.0), CORRIDOR_WALK_SPEED)
	_cam_follow = Vector3.ZERO
	hud.set_enemies(0)
	hud.set_prompt("穿过%s回廊 · 前往下一间房…" % String(theme["name"]))


## 走到回廊尽头：关闭自动行走，再按原来的过门规则进入下一间房（从这扇门进来，站在对面门内侧）
func _finish_corridor() -> void:
	if not _corridor_active:
		return
	_corridor_active = false
	var nxt: Vector2i = _corridor_next
	var dir: String = _corridor_dir
	_corridor_next = Vector2i.ZERO
	_corridor_dir = ""
	if is_instance_valid(player):
		player.set_auto_walk(false)
	_enter_room(nxt, dir)


## 复位走廊状态（回到选武器 / 重开 / 中途直接调 _enter_room 时保险用）
func _cancel_corridor() -> void:
	if _corridor_active:
		_corridor_active = false
		if is_instance_valid(player):
			player.set_auto_walk(false)
	_corridor_next = Vector2i.ZERO
	_corridor_dir = ""


## 门的真实 3D 位置：开在房间北墙 / 东西墙的 wall_doorway 门洞里（南门没有墙，立在 DOOR_POS 上）
func _door_gate_pose(dir: String) -> Dictionary:
	match dir:
		"N": return {"pos": Vector3(0.0, 0.0, -9.44), "yaw": 0.0}
		"S": return {"pos": Vector3(0.0, 0.0, 9.55), "yaw": PI}
		"W": return {"pos": Vector3(-18.18, 0.0, 0.0), "yaw": PI * 0.5}
		"E": return {"pos": Vector3(18.18, 0.0, 0.0), "yaw": -PI * 0.5}
	return {"pos": Vector3.ZERO, "yaw": 0.0}


func _door_mesh(size: Vector3, pos: Vector3, mat: ShaderMaterial, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


## 每个方向有相邻房间就摆一扇真 3D 铁栅门（嵌在墙上的门洞里）+ 门口光圈 + 顶部文字
func _build_doors() -> void:
	var iron_col := Color(0.34, 0.37, 0.48)
	var gate_w := 2.9
	var gate_h := 2.72
	var gate_base := 0.56
	for dir in dungeon.neighbors(current_cell):
		var root := Node3D.new()
		root.name = "Door_" + String(dir)
		root.position = DOOR_POS[dir]

		# --- 3D 门体：挂在 _room_root（世界坐标），不随门口标签/光圈移动 ---
		var pose := _door_gate_pose(dir)
		var gate_root := Node3D.new()
		gate_root.name = "Gate_" + String(dir)
		gate_root.position = pose["pos"]
		gate_root.rotation.y = float(pose["yaw"])
		_room_root.add_child(gate_root)

		var mat := ModelStyle.make_toon(null, iron_col, Color.WHITE, {"ink": 0.82, "shade_floor": 0.58})
		var gate := Node3D.new()
		gate.name = "GateBars"
		gate_root.add_child(gate)
		for i in 7:
			var gx: float = -gate_w * 0.5 + float(i) * (gate_w / 6.0)
			_door_mesh(Vector3(0.13, gate_h, 0.13), Vector3(gx, gate_base + gate_h * 0.5, 0.0), mat, gate)
			# 栅条尖头
			var tip := _door_mesh(Vector3(0.17, 0.22, 0.17), Vector3(gx, gate_base + gate_h + 0.10, 0.0), mat, gate)
			tip.rotation_degrees = Vector3(45.0, 0.0, 0.0)
		for yy in [gate_base + 0.22, gate_base + gate_h * 0.52, gate_base + gate_h - 0.16]:
			_door_mesh(Vector3(gate_w + 0.34, 0.15, 0.17), Vector3(0.0, yy, 0.0), mat, gate)
		# 两侧门柱 + 横梁：石质门框，敞开/封锁都不发光（只有栅门与地面光圈提示状态）
		var frame_mat := ModelStyle.make_toon(null, Color(0.40, 0.44, 0.58), Color.WHITE, {"ink": 0.84, "shade_floor": 0.54})
		for sx in [-1.0, 1.0]:
			_door_mesh(Vector3(0.38, 3.75, 0.62), Vector3(sx * (gate_w * 0.5 + 0.32), 1.875, 0.0), frame_mat, gate_root)
			_door_mesh(Vector3(0.62, 0.42, 0.74), Vector3(sx * (gate_w * 0.5 + 0.32), 3.86, 0.0), frame_mat, gate_root)
		_door_mesh(Vector3(gate_w + 1.12, 0.36, 0.62), Vector3(0.0, 3.62, 0.0), frame_mat, gate_root)
		_door_mesh(Vector3(gate_w + 1.12, 0.22, 0.56), Vector3(0.0, 3.98, 0.0), frame_mat, gate_root)

		# --- 门口提示文字 + 地面光圈（留在 DOOR_POS，和触发判定对齐）---
		var lb := Label3D.new()
		lb.text = "可通行"
		lb.font = Fx.label_font()
		lb.font_size = 44
		lb.pixel_size = 0.007
		lb.outline_size = 14
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.position = Vector3(0.0, DOOR_SPRITE_H + 1.25, 0.0)
		root.add_child(lb)

		var ring := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.6, 2.6)
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_texture = RING_TEX
		ring_mat.albedo_color = Color(1.0, 0.86, 0.4)
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring.mesh = q
		ring.material_override = ring_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		ring.position = Vector3(0.0, 0.07, 0.0)
		root.add_child(ring)

		_room_root.add_child(root)
		_doors[dir] = {"sprite": null, "gate": gate, "label": lb, "mat": mat, "ring_mat": ring_mat, "open": cleared_or_default()}


func cleared_or_default() -> bool:
	if dungeon == null:
		return true
	var room: Dictionary = dungeon.room_at(current_cell)
	return bool(room.get("cleared", true))


## 根据当前房间是否已清空，刷新所有门：开 = 金栅升起 + 金光「可通行」，关 = 铁栅落下 + 暗红「已封锁」
func _update_doors() -> void:
	var room: Dictionary = dungeon.room_at(current_cell)
	var cleared: bool = bool(room.get("cleared", true))
	for dir in _doors.keys():
		var d: Dictionary = _doors[dir]
		var lb: Label3D = d["label"]
		var mat: ShaderMaterial = d["mat"]
		var ring_mat: StandardMaterial3D = d["ring_mat"]
		var gate: Node3D = d["gate"]
		var was_open: bool = bool(d.get("open", cleared))
		if cleared:
			lb.text = "可通行"
			lb.modulate = Color(1.0, 0.9, 0.55)
			ring_mat.albedo_color = Color(1.0, 0.86, 0.4, 0.95)
			mat.set_shader_parameter("base_color", Color(0.78, 0.62, 0.30))
			mat.set_shader_parameter("glow_color", Color(1.0, 0.72, 0.30))
			mat.set_shader_parameter("glow", 0.85)
			if was_open != cleared or not gate.has_meta("settled"):
				gate.set_meta("settled", true)
				gate.visible = false          # 门开了：铁栅升起收进墙里
		else:
			lb.text = "已封锁"
			lb.modulate = Color(1.0, 0.45, 0.4)
			ring_mat.albedo_color = Color(1.0, 0.3, 0.26, 0.8)
			mat.set_shader_parameter("base_color", Color(0.34, 0.37, 0.48))
			mat.set_shader_parameter("glow_color", Color(1.0, 0.25, 0.2))
			mat.set_shader_parameter("glow", 0.12)
			gate.visible = true
			gate.position.y = 0.0
		d["open"] = cleared


# ================================================================ 房间内容

## 普通战斗房：随机岩石 + 按主题敌人池抽怪
func _spawn_room_enemies(theme: Dictionary) -> void:
	var layer: int = WorldData.layer_index(floor_num)
	var count: int = 2 + int((layer - 1) * 0.6) + randi_range(0, 1)
	var pool: Array = theme["pool"]
	var tint: Color = (theme["tint"] as Color).lerp(Color.WHITE, 0.45)
	_enemies_alive = count
	hud.set_enemies(_enemies_alive)
	for i in count:
		var kind: int = int(pool[randi() % pool.size()])
		var e = EnemyScene.instantiate()
		e.setup(kind, floor_num, {"tint": tint})
		e.projectile_parent = fx
		var pt := _pick_spawn_point(e.radius)
		e.position = Vector3(pt.x, 0.0, pt.y)
		e.died.connect(_on_enemy_died)
		e.add_to_group("enemies")
		enemies_root.add_child(e)


## BOSS 房：第 1、2 小层是小BOSS（精英），第 3 小层是大BOSS
func _spawn_boss(theme: Dictionary) -> void:
	var sub: int = WorldData.subfloor_of(floor_num)
	var big: bool = sub == WorldData.SUBFLOORS_PER_LAYER
	var info: Dictionary
	var opts: Dictionary = {}
	if big:
		info = theme["boss"]
		opts = {"big_boss": true, "name": info["name"], "tint": info["tint"]}
	else:
		info = theme["miniboss"]
		opts = {"elite": true, "name": info["name"], "tint": info["tint"]}
	var e = EnemyScene.instantiate()
	e.setup(int(info["kind"]), floor_num, opts)
	e.projectile_parent = fx
	e.position = Vector3(0.0, 0.0, -1.6)
	e.died.connect(_on_enemy_died)
	enemies_root.add_child(e)
	_enemies_alive = 1
	if big:
		hud.set_enemies_text("大BOSS：%s" % info["name"])
	else:
		hud.set_enemies_text("小BOSS：%s" % info["name"])
	hud.set_prompt("BOSS 房 · 蓝光可用防御挡下并防反，红光只能闪避")
	_add_name_tag(e, String(info["name"]), Color(1.0, 0.45, 0.4) if big else Color(1.0, 0.8, 0.35), e.top_y() + 0.45)


## 在敌人头顶挂一个名字标签（BOSS 用）
func _add_name_tag(e, text: String, color: Color, y: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Fx.label_font()
	l.font_size = 44
	l.pixel_size = 0.007
	l.outline_size = 14
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = Vector3(0.0, y, 0.0)
	e.add_child(l)


## 宝箱房：宝箱立牌前悬浮一个金色「余烬结晶」，走近拾取 +15 金币（数值见 economy.gd :: TREASURE_COINS）
func _spawn_treasure() -> void:
	var val: int = Economy.TREASURE_COINS
	var root := Node3D.new()
	# 3D 宝箱高台在 (0,0,-2.6)、宝箱顶约 2.4m：结晶浮在宝箱正上方 3.05m，走到高台前即可拾取
	root.position = Vector3(0.0, 0.0, -2.6)
	root.add_to_group("pickup")
	root.set_meta("value", val)

	var sp := Sprite3D.new()
	sp.texture = RING_TEX
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.transparent = true
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.pixel_size = 0.007
	sp.modulate = Color(1.0, 0.82, 0.35, 0.95)
	sp.position = Vector3(0.0, 3.05, 0.0)
	root.add_child(sp)

	var lb := Label3D.new()
	lb.text = "余烬结晶 · 拾取 +%d 金币" % val
	lb.font = Fx.label_font()
	lb.font_size = 44
	lb.pixel_size = 0.007
	lb.outline_size = 14
	lb.modulate = Color(1.0, 0.86, 0.45)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.position = Vector3(0.0, 3.85, 0.0)
	root.add_child(lb)

	_room_root.add_child(root)


func _pickup_crystal(node: Node) -> void:
	var val: int = int(node.get_meta("value", Economy.TREASURE_COINS))
	var got: int = _add_coins(val, "treasure")
	hud.set_coins(coins)
	var pos: Vector3 = node.position
	node.remove_from_group("pickup")
	node.queue_free()
	Fx.popup(self, pos, "+%d 金币" % got, Color(1.0, 0.86, 0.4), 56)
	Fx.ring_burst(self, pos, 1.4, Color(1.0, 0.86, 0.4), 0.35, 0.3)
	hud.set_prompt("拾取了余烬结晶：+%d 金币" % got)


## 商店房：三件商品摆在房间中央，走近且金币足够就自动购买（商品表见 economy.gd :: SHOP_OFFERS）
func _spawn_shop_items() -> void:
	# 房间放大后三件商品横向拉开，避免名称/价格文字互相叠在一起看不清
	var xs := [-4.8, 0.0, 4.8]
	for i in Economy.SHOP_OFFERS.size():
		var offer: Dictionary = Economy.SHOP_OFFERS[i]
		var root := Node3D.new()
		root.position = Vector3(xs[i], 0.0, -1.8)   # 往房间深处摆一点，避免进房瞬间就踩到商品
		root.add_to_group("shop_item")
		root.set_meta("offer", offer)
		root.set_meta("sold", false)

		var ring := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.0, 2.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = RING_TEX
		mat.albedo_color = Color(1.0, 0.82, 0.35, 0.9)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ring.mesh = q
		ring.material_override = mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		ring.position = Vector3(0.0, 0.07, 0.0)
		root.add_child(ring)

		var lb := Label3D.new()
		lb.text = "%s\n%d 金币 · %s" % [offer["name"], int(offer["price"]), offer["desc"]]
		lb.font = Fx.label_font()
		lb.font_size = 44
		lb.pixel_size = 0.007
		lb.outline_size = 14
		lb.modulate = Color(1.0, 0.9, 0.55)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.position = Vector3(0.0, 2.0, 0.0)
		root.add_child(lb)

		_room_root.add_child(root)


func _try_buy(node: Node) -> void:
	if _shop_msg_cd > 0.0:
		return
	var offer: Dictionary = node.get_meta("offer")
	var price: int = int(offer["price"])
	if coins < price:
		_shop_msg_cd = 0.7
		hud.set_prompt("金币不足：%s 需要 %d 金币（当前 %d）" % [offer["name"], price, coins])
		return
	coins -= price
	coins_spent += price
	hud.set_coins(coins)
	var amount: float = float(offer.get("amount", 0.0))
	match offer["id"]:
		"heal":
			player.heal(amount)
		"damage":
			player.damage += amount
		"max_hp":
			player.max_hp += amount
			player.hp = minf(player.hp + amount, player.max_hp)
			player.hp_changed.emit(player.hp, player.max_hp)
	node.set_meta("sold", true)
	node.remove_from_group("shop_item")
	node.visible = false
	var pos: Vector3 = node.position
	Fx.popup(self, pos, "已购买：%s" % offer["name"], Color(0.6, 1.0, 0.7), 54)
	Fx.ring_burst(self, pos, 1.4, Color(0.6, 1.0, 0.7), 0.35, 0.3)
	hud.set_prompt("已购买：%s（-%d 金币）" % [offer["name"], price])


## 随机摆放岩石障碍物（离出生点和其他岩石保持距离）
func _spawn_rocks() -> void:
	var count: int = clampi(2 + WorldData.layer_index(floor_num), 3, 7)
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < count and tries < 200:
		tries += 1
		var p := _random_arena_point(1.75)
		if p.distance_to(Vector2.ZERO) < 2.6:
			continue
		if is_instance_valid(player) and p.distance_to(Vector2(player.position.x, player.position.z)) < 2.6:
			continue
		if _hits_room_prop(p, 0.75):
			continue
		var ok := true
		for q in placed:
			if p.distance_to(q) < 4.0:
				ok = false
				break
		if ok:
			placed.append(p)
			_create_rock(p)


func _create_rock(p: Vector2) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(p.x, 0.0, p.y)
	body.add_to_group("obstacles")

	var sp := Sprite3D.new()
	sp.texture = ROCK_TEX
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.pixel_size = ROCK_SPRITE_H / float(ROCK_TEX.get_height())
	sp.position = Vector3(0.0, ROCK_SPRITE_H * 0.5, 0.0)
	sp.flip_h = randf() < 0.5
	body.add_child(sp)

	var sh := MeshInstance3D.new()
	sh.mesh = _make_shadow_mesh(1.85)
	sh.position = Vector3(0.0, 0.03, 0.0)
	body.add_child(sh)

	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = ROCK_RADIUS
	shape.height = 1.6
	cs.shape = shape
	cs.position = Vector3(0.0, 0.8, 0.0)
	body.add_child(cs)

	obstacles.add_child(body)


func _make_shadow_mesh(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = SHADOW_TEX
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = mat
	return q


## 返回 XZ 平面上的一个出生点（Vector2.x 对应世界 X，Vector2.y 对应世界 Z）
func _pick_spawn_point(enemy_radius: float) -> Vector2:
	for i in 60:
		var p := _random_arena_point(enemy_radius + 0.75)
		if p.distance_to(Vector2(player.position.x, player.position.z)) < 6.0:
			continue
		if _hits_room_prop(p, enemy_radius + 0.35):
			continue
		var ok := true
		for rock in obstacles.get_children():
			if p.distance_to(Vector2(rock.position.x, rock.position.z)) < 2.0 + enemy_radius:
				ok = false
				break
		if ok:
			for other in enemies_root.get_children():
				if not other.is_in_group("enemies"):
					continue
				if p.distance_to(Vector2(other.position.x, other.position.z)) < 1.75:
					ok = false
					break
		if ok:
			return p
	return _random_arena_point(enemy_radius + 0.75)


## 地图上的随机点（在场地矩形 + 相机可见梯形内；近景两侧会收窄，不会刷到屏幕外）
func _random_arena_point(margin: float) -> Vector2:
	var z_lo: float = ARENA.position.y + margin
	var z_hi: float = minf(ARENA.end.y - margin, 8.6)
	if z_hi < z_lo:
		z_hi = z_lo
	var z: float = randf_range(z_lo, z_hi)
	var half: float = minf(ARENA.end.x - margin, _visible_half_width(z) - margin - 0.25)
	half = maxf(half, 0.0)
	var x: float = randf_range(-half, half)
	return Vector2(x, z)


## 相机在高度 0 的地面上、深度 z 处能看到的半宽（米）——用来把角色钳制在可见区域里
func _visible_half_width(z: float) -> float:
	var pitch: float = absf(deg_to_rad(camera.rotation_degrees.x))
	var fwd_y: float = -sin(pitch)
	var fwd_z: float = -cos(pitch)
	var depth: float = (0.0 - _cam_base.y) * fwd_y + (z - _cam_base.z) * fwd_z
	depth = maxf(depth, 0.5)
	var half_h: float = tan(deg_to_rad(camera.fov * 0.5)) * depth
	return half_h * (VIEW_W / VIEW_H)


## 钳制到可见场地（梯形：越靠近屏幕下方，可见宽度越窄）
func _clamp_xz(p: Vector3) -> Vector3:
	var z: float = clampf(p.z, ARENA.position.y + 0.7, ARENA.end.y - 0.7)
	var hw: float = minf(ARENA.end.x - 0.7, _visible_half_width(z) - 0.75)
	hw = maxf(hw, 0.0)
	return Vector3(clampf(p.x, -hw, hw), 0.0, z)


## 随机点是否撞到 RoomProps 布景（柱子/火盆/宝箱/摊位/巨门）
func _hits_room_prop(p: Vector2, pad: float) -> bool:
	if _props == null:
		return false
	for o in _props.obstacle_points():
		var op: Vector2 = o["pos"]
		if p.distance_to(op) < float(o["radius"]) + pad:
			return true
	return false


# ================================================================ 玩家攻击 → 生成判定与特效

## 近战挥砍：创建一个球形判定的挥砍弧光（剑 / 双刀 / 重锤的普攻）
func _on_player_attack(pos: Vector3, yaw: float, range_scale: float, dmg: float, is_counter: bool) -> void:
	var s = SlashScene.instantiate()
	s.position = Vector3(pos.x, 0.0, pos.z)
	s.rotation.y = yaw
	s.damage = dmg
	s.knockback = 6.5 * (1.5 if is_counter else 1.0)
	s.energy_gain = 8.0
	s.is_counter = is_counter
	s.owner_player = player
	s.game = self
	s.scale = Vector3(range_scale, range_scale, range_scale)
	var sp = s.get_node_or_null("Sprite")
	if sp != null:
		sp.modulate = Color(1.0, 0.82, 0.35, 0.95) if is_counter else Color(1, 1, 1, 0.95)
	fx.add_child(s)
	Fx.shake(self, 0.03)


## 玩家投射物（箭矢 / 魔法弹 / 剑气 / 追踪弹）
func _on_projectile_requested(origin: Vector3, dir: Vector3, spec: Dictionary) -> void:
	var p = PlayerProjectileScene.instantiate()
	p.position = Vector3(origin.x, 0.0, origin.z)
	p.direction = Vector3(dir.x, 0.0, dir.z)
	p.damage = float(spec.get("damage", 10.0))
	p.speed = float(spec.get("speed", 14.0))
	p.pierce = int(spec.get("pierce", 0))
	p.homing = float(spec.get("homing", 0.0))
	p.lifetime = float(spec.get("lifetime", 1.0))
	p.radius = float(spec.get("radius", 0.3))
	p.color = spec.get("color", Color.WHITE)
	p.knockback = float(spec.get("knockback", 4.0))
	p.energy_gain = float(spec.get("energy_gain", 8.0))
	p.is_counter = bool(spec.get("is_counter", false))
	p.sprite_scale = float(spec.get("scale", 1.0))
	p.texture_path = String(spec.get("texture", ""))
	p.pixel_size_override = float(spec.get("pixel_size", 0.0))
	p.owner_player = player
	p.game = self
	fx.add_child(p)


## 圆形范围伤害（砸地冲击、突进斩落点等特攻）
func _on_aoe_requested(pos: Vector3, radius: float, dmg: float, delay: float, color: Color, is_counter: bool, energy_gain: float) -> void:
	_spawn_aoe(pos, radius, dmg, delay, color, is_counter, 6.5, energy_gain)


func _spawn_aoe(pos: Vector3, radius: float, dmg: float, delay: float, color: Color, is_counter: bool, knockback: float = 6.5, energy_gain: float = 0.0) -> void:
	var a = AoeBurstScene.instantiate()
	a.position = Vector3(pos.x, 0.0, pos.z)
	a.radius = radius
	a.damage = dmg
	a.delay = delay
	a.color = color
	a.knockback = knockback
	a.energy_gain = energy_gain
	a.is_counter = is_counter
	a.owner_player = player
	a.game = self
	fx.add_child(a)


## 五把武器的大招（武器专属演出 + 范围伤害）
func _on_ultimate_requested(weapon_id: String, pos: Vector3, aim_point: Vector3, is_counter: bool, dmg: float) -> void:
	var data: Dictionary = Weapons.get_data(weapon_id)
	Fx.popup(self, pos, "大招 · %s！" % data["ult"]["name"], Color(1.0, 0.86, 0.35), 72)
	match weapon_id:
		"sword":
			# 剑阵：以自身为中心的大范围斩击 + 环绕的剑光
			_spawn_aoe(pos, 4.6, dmg, 0.1, Color(0.75, 0.9, 1.0), is_counter, 6.0, 0.0)
			for i in 6:
				var ang := float(i) * TAU / 6.0
				var p := pos + Vector3(cos(ang), 0.0, sin(ang)) * 2.6
				Fx.slash_fx(self, p, Color(0.8, 0.95, 1.0), 1.7, 0.45)
			shake_camera(0.55)
		"dual":
			# 旋风连斩：连续三次范围斩击
			for i in 3:
				_spawn_aoe(pos, 3.2, dmg / 3.0, 0.06 + 0.14 * i, Color(0.6, 0.95, 1.0), is_counter, 4.0, 0.0)
			shake_camera(0.35)
		"bow":
			# 箭雨：在瞄准位置降下大范围箭雨
			var c := _clamp_xz(aim_point)
			_spawn_aoe(c, 4.2, dmg, 0.35, Color(0.6, 1.0, 0.65), is_counter, 4.0, 0.0)
			for i in 8:
				var off := Vector3(randf_range(-2.2, 2.2), 0.0, randf_range(-2.2, 2.2))
				Fx.slash_fx(self, c + off, Color(0.7, 1.0, 0.75), 0.9, 0.4)
			shake_camera(0.3)
		"hammer":
			# 大地震击：超大范围重击
			_spawn_aoe(pos, 6.2, dmg, 0.25, Color(1.0, 0.72, 0.3), is_counter, 14.0, 0.0)
			shake_camera(1.0)
		"staff":
			# 魔法爆发：自身周围的大范围魔法伤害
			_spawn_aoe(pos, 5.2, dmg, 0.15, Color(0.85, 0.55, 1.0), is_counter, 5.0, 0.0)
			shake_camera(0.45)


## 命中敌人时的打击反馈：伤害飘字 + 屏幕震动
func on_enemy_hit(_enemy, dealt: float, world_pos: Vector3, is_counter: bool = false) -> void:
	if dealt <= 0.0:
		return
	if is_counter:
		Fx.popup(self, world_pos, "防反 %d" % int(round(dealt)), Color(1.0, 0.82, 0.3), 68)
		shake_camera(0.16)
	elif dealt >= 25.0:
		Fx.popup(self, world_pos, str(int(round(dealt))), Color(1.0, 0.92, 0.7), 66)
		shake_camera(0.1)
	else:
		Fx.popup(self, world_pos, str(int(round(dealt))), Color(0.98, 0.95, 0.85), 50)
		shake_camera(0.05)


## 闪避时留下几道残影
func _on_player_dash(pos: Vector3, dir: Vector3, flip: bool) -> void:
	for i in 3:
		var ghost := Sprite3D.new()
		ghost.texture = PLAYER_TEX
		ghost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		ghost.shaded = false
		ghost.double_sided = true
		ghost.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		ghost.transparent = true
		ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ghost.pixel_size = PLAYER_SPRITE_H / float(PLAYER_TEX.get_height())
		ghost.flip_h = flip
		ghost.position = pos + dir * float(i + 1) * 0.65 + Vector3(0.0, PLAYER_SPRITE_H * 0.5, 0.0)
		ghost.modulate = Color(0.6, 0.85, 1.0, 0.45)
		fx.add_child(ghost)
		var tw := create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
		tw.tween_callback(ghost.queue_free)


# ================================================================ 房间清空 / 奖励 / 结算

func _on_enemy_died(enemy) -> void:
	kills += 1
	# 击杀掉金币（数值见 economy.gd；海克斯「财富猎手」会让金币 ×1.5）
	var drop: int = Economy.kill_coins(floor_num, enemy.is_miniboss, enemy.is_big_boss)
	var got: int = _add_coins(drop, "kill")
	Fx.popup(self, enemy.global_position, "+%d 金币" % got, Color(1.0, 0.85, 0.35), 42)
	# 海克斯「财富猎手」：击杀回血
	if is_instance_valid(player) and player.alive and player.kill_heal > 0.0:
		player.heal(player.kill_heal)

	_enemies_alive = maxi(_enemies_alive - 1, 0)
	hud.set_enemies(_enemies_alive)
	hud.set_kills(kills)
	if _enemies_alive == 0 and state == State.PLAYING and is_instance_valid(player) and player.alive:
		_on_room_cleared()


func _on_room_cleared() -> void:
	var room: Dictionary = dungeon.room_at(current_cell)
	room["cleared"] = true
	_update_doors()
	hud.set_map(dungeon, current_cell)
	if room["type"] == Dungeon.TYPE_BOSS:
		hud.set_prompt("BOSS 已被击败 · 选择一张海克斯后进入下一小层")
		_open_reward()
	elif room["type"] == Dungeon.TYPE_BATTLE:
		# 战斗房首次清空奖励（BOSS 房不算，BOSS 本身掉币已给）
		var bonus: int = _add_coins(Economy.room_clear_bonus(floor_num), "clear")
		if is_instance_valid(player):
			Fx.popup(self, player.position + Vector3(0.0, 2.5, 0.0), "清房奖励 +%d 金币" % bonus, Color(1.0, 0.9, 0.5), 46)
		hud.set_prompt("房间已清空（清房奖励 +%d 金币）· 房门已开启，走近门前往相邻房间" % bonus)
		Fx.ring_burst(self, player.position, 1.6, Color(0.6, 1.0, 0.7), 0.4, 0.3)
	else:
		hud.set_prompt("房间已清空 · 房门已开启，走近门前往相邻房间")
		Fx.ring_burst(self, player.position, 1.6, Color(0.6, 1.0, 0.7), 0.4, 0.3)


## 打开海克斯三选一面板：每次抽 3 个互不重复的海克斯，每格各能刷新 1 次
func _open_reward() -> void:
	state = State.REWARD
	await get_tree().create_timer(0.45).timeout
	if state != State.REWARD:
		return
	_reward_hexes = Hexes.roll(floor_num, 3)
	_reward_refreshed = []
	for i in _reward_hexes.size():
		_reward_refreshed.append(false)
	hud.show_reward(_reward_hexes, _reward_refreshed)


## 刷新第 index 格海克斯（每格只能刷 1 次；不会降档、不会与原来/另两格重复）
func _on_reward_refresh(index: int) -> void:
	if state != State.REWARD or index < 0 or index >= _reward_hexes.size():
		return
	if index < _reward_refreshed.size() and _reward_refreshed[index]:
		return
	var exclude: Array[String] = []
	for i in _reward_hexes.size():
		if i != index:
			exclude.append(String(_reward_hexes[i]["id"]))
	var new_hex: Dictionary = Hexes.refresh(floor_num, _reward_hexes[index], exclude)
	_reward_hexes[index] = new_hex
	if index < _reward_refreshed.size():
		_reward_refreshed[index] = true
	hud.refresh_reward_card(index, new_hex)


func _on_reward_chosen(index: int) -> void:
	if state != State.REWARD or index < 0 or index >= _reward_hexes.size():
		return
	Hexes.apply(player, String(_reward_hexes[index]["id"]))
	hud.hide_reward()
	_reward_hexes.clear()
	_reward_refreshed.clear()
	# 站在大层最后一小层（大 BOSS 层）→ 记录大层通关：解锁下一层局外营地；首次通关该大层发首通奖励
	if WorldData.is_big_boss_floor(floor_num):
		var layer: int = WorldData.layer_index(floor_num)
		var first: bool = SaveData.record_big_boss_clear(layer)
		if first:
			var bonus: int = _add_coins(Economy.first_clear_bonus(layer), "first_clear")
			if is_instance_valid(player):
				Fx.popup(self, player.position + Vector3(0.0, 2.7, 0.0), "大层首通奖励 +%d 金币" % bonus, Color(1.0, 0.86, 0.4), 54)
	if floor_num >= WorldData.total_floors():
		# 打败了最后一个大层的大BOSS：通关（额外通关奖励，不乘倍率）
		_add_coins(Economy.VICTORY_BONUS, "victory", false)
		state = State.GAME_OVER
		_bank_run_coins(true)
		hud.show_victory(floor_num, kills, coins, SaveData.gold, _coin_breakdown_text())
		return
	floor_num += 1
	_build_floor()


func _on_player_died() -> void:
	state = State.GAME_OVER
	_bank_run_coins(false)
	hud.show_game_over(floor_num, kills, coins, SaveData.gold, _coin_breakdown_text())


## 把本局剩余金币存入营地（一局只结算一次；死亡 / 通关 / 中途返回营地都会调用）
func _bank_run_coins(victory: bool) -> int:
	if _run_banked:
		return 0
	_run_banked = true
	SaveData.finish_run(coins, floor_num, kills, victory)
	return coins


# ================================================================ 金币经济串联（F 部分）

## 清空本局金币明细（开局 / 回到武器选择时调用）
func _reset_coin_tracking() -> void:
	coin_sources = {"kill": 0, "clear": 0, "treasure": 0, "first_clear": 0, "victory": 0}
	coins_spent = 0


## 本局加金币（唯一入口）：按来源记账 → 乘 coin_mult（可关）→ 刷新 HUD
## source 取值："kill" 击杀 / "clear" 清房 / "treasure" 宝箱 / "first_clear" 大层首通 / "victory" 通关奖励
func _add_coins(amount: int, source: String, use_mult: bool = true) -> int:
	if amount <= 0:
		return 0
	var got: int = amount
	if use_mult and is_instance_valid(player) and player.coin_mult != 1.0:
		got = int(round(float(amount) * player.coin_mult))
	coins += got
	coin_sources[source] = int(coin_sources.get(source, 0)) + got
	hud.set_coins(coins)
	return got


## 结算面板上的「金币明细」一行（例：金币明细：击杀 42 · 清房 15 · 宝箱 30 · 首通 30 · 通关奖励 150 · 商店花费 12 ｜ 结余 255）
func _coin_breakdown_text() -> String:
	var parts: Array[String] = []
	for pair in Economy.SOURCE_LABELS:
		var v: int = int(coin_sources.get(String(pair[0]), 0))
		if v > 0:
			parts.append("%s %d" % [String(pair[1]), v])
	var txt: String = "金币明细："
	txt += " · ".join(parts) if parts.size() > 0 else "无进账"
	if coins_spent > 0:
		txt += " · 商店花费 %d" % coins_spent
	txt += " ｜ 结余 %d" % coins
	return txt


# ================================================================ 暂停 / 返回营地（E 部分）

## 局内按 Esc：开 / 关暂停面板
func _toggle_pause() -> void:
	if state != State.PLAYING and state != State.REWARD:
		return
	var now_paused: bool = not get_tree().paused
	get_tree().paused = now_paused
	if now_paused:
		hud.show_pause()
	else:
		hud.hide_pause()


func _resume_from_pause() -> void:
	get_tree().paused = false
	hud.hide_pause()


## 暂停面板「返回营地」：结束本局，剩余金币存入营地
func _pause_back_to_hub() -> void:
	get_tree().paused = false
	hud.hide_pause()
	_bank_run_coins(false)
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


## 结算面板「返回营地」
func _back_to_hub() -> void:
	get_tree().paused = false
	hud.hide_pause()
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.is_action_pressed("pause"):
		if state == State.WEAPON_SELECT:
			get_tree().change_scene_to_file("res://scenes/hub.tscn")
		else:
			_toggle_pause()
		return
	if state == State.WEAPON_SELECT:
		var wi := -1
		if event.keycode == KEY_1:
			wi = 0
		elif event.keycode == KEY_2:
			wi = 1
		elif event.keycode == KEY_3:
			wi = 2
		elif event.keycode == KEY_4:
			wi = 3
		elif event.keycode == KEY_5:
			wi = 4
		if wi >= 0 and wi < Weapons.ORDER.size():
			_on_weapon_chosen(Weapons.ORDER[wi])
	elif state == State.GAME_OVER and event.keycode == KEY_R:
		_show_weapon_select()
	elif state == State.REWARD:
		var idx := -1
		if event.keycode == KEY_1:
			idx = 0
		elif event.keycode == KEY_2:
			idx = 1
		elif event.keycode == KEY_3:
			idx = 2
		if idx >= 0:
			_on_reward_chosen(idx)


# ================================================================ 场地

## 四面墙：3D 盒子既挡住角色/弹幕，也形成竞技场的边界
func _build_walls() -> void:
	var t := WALL_THICKNESS
	var h := WALL_HEIGHT
	var hx := ARENA.size.x * 0.5 + t * 0.5
	var hz := ARENA.size.y * 0.5 + t * 0.5
	var full_w := ARENA.size.x + t * 2.0
	var full_d := ARENA.size.y + t * 2.0
	var specs := [
		[Vector3(0.0, 0.0, -hz), Vector3(full_w, h, t)],   # 远端墙
		[Vector3(0.0, 0.0, hz), Vector3(full_w, h, t)],    # 近端墙
		[Vector3(-hx, 0.0, 0.0), Vector3(t, h, full_d)],   # 左墙
		[Vector3(hx, 0.0, 0.0), Vector3(t, h, full_d)],    # 右墙
	]
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("#1b2438")
	wall_mat.roughness = 0.9
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color("#3a4f7a")
	cap_mat.roughness = 0.7

	for spec in specs:
		var center: Vector3 = spec[0]
		var size: Vector3 = spec[1]

		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = center
		body.add_to_group("walls")

		var shape := BoxShape3D.new()
		shape.size = size
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = Vector3(0.0, h * 0.5, 0.0)
		body.add_child(cs)

		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.position = Vector3(0.0, h * 0.5, 0.0)
		mi.material_override = wall_mat
		body.add_child(mi)
		_wall_visuals.append(mi)

		# 墙顶压一条更亮的边，斜俯视下边界更清楚
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(size.x + 0.06, 0.14, size.z + 0.06)
		cap.mesh = cm
		cap.position = Vector3(0.0, h + 0.07, 0.0)
		cap.material_override = cap_mat
		body.add_child(cap)
		_wall_visuals.append(cap)

		walls.add_child(body)


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()