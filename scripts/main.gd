extends Node2D
## 主流程：一局肉鸽从开始到结束的完整循环
## 开始一局 → 生成随机房间(岩石+敌人) → 清空房间 → 三选一强化 → 下一层 → 死亡结算 → 重新开始

const PlayerScene := preload("res://scenes/player.tscn")
const EnemyScene := preload("res://scenes/enemy.tscn")
const SlashScene := preload("res://scenes/slash.tscn")
const EnemyScript := preload("res://scripts/enemy.gd")
const Upgrades := preload("res://scripts/upgrades.gd")
const PLAYER_TEX := preload("res://assets/sprites/player.png")
const ROCK_TEX := preload("res://assets/sprites/rock.png")

enum State { PLAYING, REWARD, GAME_OVER }

const VIEW_SIZE := Vector2(1280.0, 720.0)
const WALL_THICKNESS := 40.0
const ARENA := Rect2(40.0, 40.0, 1200.0, 640.0)   # 可活动区域（墙内侧）
const BOSS_INTERVAL := 5

var state: int = State.PLAYING
var floor_num: int = 1
var kills: int = 0
var player = null

var _enemies_alive: int = 0
var _reward_ids: Array[String] = []

@onready var floor_rect: TextureRect = $Floor
@onready var walls: Node2D = $Walls
@onready var obstacles: Node2D = $Obstacles
@onready var actors: Node2D = $Actors
@onready var enemies_root: Node2D = $Actors/Enemies
@onready var fx: Node2D = $FX
@onready var hud = $HUD


func _ready() -> void:
	randomize()
	_build_walls()
	hud.reward_chosen.connect(_on_reward_chosen)
	hud.restart_requested.connect(start_run)
	start_run()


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
	player.position = Vector2(640, 360)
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
	floor_rect.modulate = Color.from_hsv(randf_range(0.55, 0.72), 0.18, 1.0)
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
		var p := _random_arena_point(70.0)
		if p.distance_to(Vector2(640, 360)) < 170.0:
			continue
		var ok := true
		for q in placed:
			if p.distance_to(q) < 160.0:
				ok = false
				break
		if ok:
			placed.append(p)
			_create_rock(p)


func _create_rock(p: Vector2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = p
	body.add_to_group("obstacles")

	var sp := Sprite2D.new()
	sp.texture = ROCK_TEX
	sp.flip_h = randf() < 0.5
	sp.rotation = randf_range(-0.35, 0.35)
	body.add_child(sp)

	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 22.0
	cs.shape = shape
	body.add_child(cs)

	obstacles.add_child(body)


func _spawn_enemies() -> void:
	var kinds := _enemy_list_for_floor(floor_num)
	_enemies_alive = kinds.size()
	hud.set_enemies(_enemies_alive)
	for k in kinds:
		var e = EnemyScene.instantiate()
		e.setup(k, floor_num)
		e.projectile_parent = fx
		e.position = _pick_spawn_point(e.radius)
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


func _pick_spawn_point(enemy_radius: float) -> Vector2:
	for i in 60:
		var p := _random_arena_point(enemy_radius + 30.0)
		if p.distance_to(player.position) < 260.0:
			continue
		var ok := true
		for rock in obstacles.get_children():
			if p.distance_to(rock.position) < 80.0 + enemy_radius:
				ok = false
				break
		if ok:
			for other in enemies_root.get_children():
				if p.distance_to(other.position) < 70.0:
					ok = false
					break
		if ok:
			return p
	return _random_arena_point(enemy_radius + 30.0)


func _random_arena_point(margin: float) -> Vector2:
	return Vector2(
		randf_range(ARENA.position.x + margin, ARENA.end.x - margin),
		randf_range(ARENA.position.y + margin, ARENA.end.y - margin)
	)


# ================================================================ 战斗事件

func _on_player_attack(pos: Vector2, rot: float, dmg: float, range_scale: float) -> void:
	var s = SlashScene.instantiate()
	s.position = pos
	s.rotation = rot
	s.damage = dmg
	s.owner_player = player
	s.scale = Vector2(range_scale, range_scale)
	fx.add_child(s)


## 闪避时留下几道残影
func _on_player_dash(pos: Vector2, dir: Vector2, flip: bool) -> void:
	for i in 3:
		var ghost := Sprite2D.new()
		ghost.texture = PLAYER_TEX
		ghost.flip_h = flip
		ghost.position = pos + dir * (i + 1) * 26.0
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

## 四面墙：既挡住角色/弹幕，也画出边界
func _build_walls() -> void:
	var t := WALL_THICKNESS
	var specs := [
		[Vector2(VIEW_SIZE.x * 0.5, t * 0.5), Vector2(VIEW_SIZE.x, t)],              # 上
		[Vector2(VIEW_SIZE.x * 0.5, VIEW_SIZE.y - t * 0.5), Vector2(VIEW_SIZE.x, t)], # 下
		[Vector2(t * 0.5, VIEW_SIZE.y * 0.5), Vector2(t, VIEW_SIZE.y)],              # 左
		[Vector2(VIEW_SIZE.x - t * 0.5, VIEW_SIZE.y * 0.5), Vector2(t, VIEW_SIZE.y)], # 右
	]
	for spec in specs:
		var center: Vector2 = spec[0]
		var size: Vector2 = spec[1]

		var body := StaticBody2D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = center
		body.add_to_group("walls")

		var shape := RectangleShape2D.new()
		shape.size = size
		var cs := CollisionShape2D.new()
		cs.shape = shape
		body.add_child(cs)

		var rect := ColorRect.new()
		rect.color = Color("#0f1320")
		rect.position = -size * 0.5
		rect.size = size
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(rect)

		# 内侧一条细亮边，让边界更清楚
		var rim := ColorRect.new()
		rim.color = Color("#2b3654")
		rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if size.x > size.y:      # 上下墙
			rim.position = Vector2(-size.x * 0.5, size.y * 0.5 - 4.0 if center.y < VIEW_SIZE.y * 0.5 else -size.y * 0.5)
			rim.size = Vector2(size.x, 4.0)
		else:                    # 左右墙
			rim.position = Vector2(size.x * 0.5 - 4.0 if center.x < VIEW_SIZE.x * 0.5 else -size.x * 0.5, -size.y * 0.5)
			rim.size = Vector2(4.0, size.y)
		body.add_child(rim)

		walls.add_child(body)


func _clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()