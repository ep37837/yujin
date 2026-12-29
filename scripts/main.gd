extends Node3D
## 主流程（2.5D）：一局肉鸽从开始到结束的完整循环
## 3D 场景 + 倾斜向下的斜俯视相机；角色/敌人是朝向相机的 Sprite3D 精灵，
## 移动与判定都在 XZ 水平面上（y = 0 为地面）。
## 开始一局 → 生成随机房间(岩石+敌人) → 清空房间 → 三选一强化 → 下一层 → 死亡结算 → 重新开始

const PlayerScene := preload("res://scenes/player.tscn")
const EnemyScene := preload("res://scenes/enemy.tscn")
const SlashScene := preload("res://scenes/slash.tscn")
const EnemyScript := preload("res://scripts/enemy.gd")
const Upgrades := preload("res://scripts/upgrades.gd")
const PLAYER_TEX := preload("res://assets/sprites/player.png")
const ROCK_TEX := preload("res://assets/sprites/rock.png")
const SHADOW_TEX := preload("res://assets/sprites/shadow.png")

enum State { PLAYING, REWARD, GAME_OVER }

# ---------- 场地尺寸（单位：米；原 2D 的 40 像素 = 1 米） ----------
const ARENA := Rect2(-14.0, -7.5, 28.0, 15.0)  # XZ 平面上可活动的矩形（x, z）
const WALL_THICKNESS := 0.8
const WALL_HEIGHT := 2.4
const BOSS_INTERVAL := 5
const ROCK_RADIUS := 0.55
const PLAYER_SPRITE_H := 2.35
const ROCK_SPRITE_H := 1.55

var state: int = State.PLAYING
var floor_num: int = 1
var kills: int = 0
var player = null

var _enemies_alive: int = 0
var _reward_ids: Array[String] = []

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
	_setup_stage()
	_build_walls()
	hud.reward_chosen.connect(_on_reward_chosen)
	hud.restart_requested.connect(start_run)
	start_run()


# ================================================================ 场景与相机

## 斜俯视相机（类似《哈迪斯》的倾斜俯视）与主光源
func _setup_stage() -> void:
	camera.position = Vector3(0.0, 16.5, 10.3)
	camera.rotation_degrees = Vector3(-58.0, 0.0, 0.0)
	camera.fov = 46.0
	camera.current = true

	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true


# ================================================================ 一局开始

func start_run() -> void:
	# 清掉上一局的玩家、敌人、岩石、特效
	if is_instance_valid(player):
		actors.remove_child(player)
		player.queue_free()
	_clear_children(enemies_root)
	_clear_children(obstacles)
	_clear_children(fx)

	floor_num = 1
	kills = 0
	state = State.PLAYING
	hud.hide_reward()
	hud.hide_game_over()
	hud.set_floor(floor_num)
	hud.set_kills(0)

	player = PlayerScene.instantiate()
	player.position = Vector3.ZERO
	actors.add_child(player)
	player.hp_changed.connect(hud.update_hp)
	player.died.connect(_on_player_died)
	player.attack_requested.connect(_on_player_attack)
	player.dash_started.connect(_on_player_dash)
	hud.update_hp(player.hp, player.max_hp)

	_build_floor()


# ================================================================ 房间生成

func _build_floor() -> void:
	_clear_children(enemies_root)
	_clear_children(obstacles)
	# 每层地面换一个淡淡的色调（乘在贴图颜色上）
	var mat = floor_mesh.get_active_material(0)
	if mat is StandardMaterial3D:
		(mat as StandardMaterial3D).albedo_color = Color.from_hsv(randf_range(0.55, 0.72), 0.18, 1.0)
	_spawn_rocks()
	_spawn_enemies()
	state = State.PLAYING


## 随机摆放岩石障碍物（离出生点和其他岩石保持距离）
func _spawn_rocks() -> void:
	var count: int = mini(2 + floor_num, 9)
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < count and tries < 200:
		tries += 1
		var p := _random_arena_point(1.75)
		if p.distance_to(Vector2.ZERO) < 4.25:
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


func _spawn_enemies() -> void:
	var kinds := _enemy_list_for_floor(floor_num)
	_enemies_alive = kinds.size()
	hud.set_enemies(_enemies_alive)
	for k in kinds:
		var e = EnemyScene.instantiate()
		e.setup(k, floor_num)
		e.projectile_parent = fx
		var p := _pick_spawn_point(e.radius)
		e.position = Vector3(p.x, 0.0, p.y)
		e.died.connect(_on_enemy_died)
		enemies_root.add_child(e)


## 根据层数决定这一层的敌人组合
func _enemy_list_for_floor(f: int) -> Array:
	var list: Array = []
	# 每 5 层是 Boss 层：1 只 Boss + 若干史莱姆
	if f % BOSS_INTERVAL == 0:
		list.append(EnemyScript.Kind.BOSS)
		for i in 2 + int(f / BOSS_INTERVAL):
			list.append(EnemyScript.Kind.SLIME)
		return list

	var total: int = 3 + int(f * 1.2)
	for i in total:
		var r := randf()
		if f == 1:
			list.append(EnemyScript.Kind.SLIME)                      # 第 1 层只有史莱姆
		elif f == 2:
			list.append(EnemyScript.Kind.SLIME if r < 0.6 else EnemyScript.Kind.BAT)
		elif f < 4:
			list.append(_weighted(r, [
				[EnemyScript.Kind.SLIME, 0.45],
				[EnemyScript.Kind.BAT, 0.3],
				[EnemyScript.Kind.MAGE, 0.25],
			]))
		else:
			list.append(_weighted(r, [
				[EnemyScript.Kind.SLIME, 0.35],
				[EnemyScript.Kind.BAT, 0.25],
				[EnemyScript.Kind.MAGE, 0.2],
				[EnemyScript.Kind.BRUTE, 0.2],
			]))
	return list


func _weighted(r: float, table: Array) -> int:
	var acc := 0.0
	for entry in table:
		acc += entry[1]
		if r <= acc:
			return entry[0]
	return table[table.size() - 1][0]


## 返回 XZ 平面上的一个出生点（Vector2.x 对应世界 X，Vector2.y 对应世界 Z）
func _pick_spawn_point(enemy_radius: float) -> Vector2:
	for i in 60:
		var p := _random_arena_point(enemy_radius + 0.75)
		if p.distance_to(Vector2(player.position.x, player.position.z)) < 6.5:
			continue
		var ok := true
		for rock in obstacles.get_children():
			if p.distance_to(Vector2(rock.position.x, rock.position.z)) < 2.0 + enemy_radius:
				ok = false
				break
		if ok:
			for other in enemies_root.get_children():
				if p.distance_to(Vector2(other.position.x, other.position.z)) < 1.75:
					ok = false
					break
		if ok:
			return p
	return _random_arena_point(enemy_radius + 0.75)


func _random_arena_point(margin: float) -> Vector2:
	return Vector2(
		randf_range(ARENA.position.x + margin, ARENA.end.x - margin),
		randf_range(ARENA.position.y + margin, ARENA.end.y - margin)
	)


# ================================================================ 战斗事件

func _on_player_attack(pos: Vector3, yaw: float, dmg: float, range_scale: float) -> void:
	var s = SlashScene.instantiate()
	s.position = pos
	s.rotation.y = yaw
	s.damage = dmg
	s.owner_player = player
	s.scale = Vector3(range_scale, range_scale, range_scale)
	fx.add_child(s)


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


func _on_enemy_died(enemy) -> void:
	kills += 1
	_enemies_alive = maxi(_enemies_alive - 1, 0)
	hud.set_kills(kills)
	hud.set_enemies(_enemies_alive)
	if _enemies_alive == 0 and state == State.PLAYING and is_instance_valid(player) and player.alive:
		_open_reward()


func _open_reward() -> void:
	state = State.REWARD
	await get_tree().create_timer(0.45).timeout
	if state != State.REWARD:
		return
	_reward_ids = Upgrades.roll(3)
	hud.show_reward(Upgrades.describe(_reward_ids))


func _on_reward_chosen(index: int) -> void:
	if state != State.REWARD or index < 0 or index >= _reward_ids.size():
		return
	Upgrades.apply(player, _reward_ids[index])
	hud.hide_reward()
	floor_num += 1
	hud.set_floor(floor_num)
	_build_floor()


func _on_player_died() -> void:
	state = State.GAME_OVER
	hud.show_game_over(floor_num, kills)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if state == State.GAME_OVER and event.keycode == KEY_R:
			start_run()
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

		# 墙顶压一条更亮的边，斜俯视下边界更清楚
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(size.x + 0.06, 0.14, size.z + 0.06)
		cap.mesh = cm
		cap.position = Vector3(0.0, h + 0.07, 0.0)
		cap.material_override = cap_mat
		body.add_child(cap)

		walls.add_child(body)


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()