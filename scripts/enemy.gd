extends CharacterBody2D
## 敌人：setup(kind, floor) 决定种类与数值，然后自动追击玩家

signal died(enemy)

enum Kind { SLIME, BAT, MAGE, BRUTE, BOSS }

const TEX_SLIME := preload("res://assets/sprites/enemy_slime.png")
const TEX_BAT := preload("res://assets/sprites/enemy_bat.png")
const TEX_MAGE := preload("res://assets/sprites/enemy_mage.png")
const TEX_BRUTE := preload("res://assets/sprites/enemy_brute.png")
const TEX_BOSS := preload("res://assets/sprites/enemy_boss.png")
const PROJECTILE_SCENE := preload("res://scenes/projectile.tscn")

var kind: int = Kind.SLIME
var max_hp: float = 20.0
var hp: float = 20.0
var speed: float = 70.0
var contact_damage: float = 8.0
var projectile_damage: float = 0.0
var radius: float = 18.0
var is_boss: bool = false
var projectile_parent: Node = null            # 弹幕生成到哪里（由 main 赋值）

var sprite: Sprite2D
var collision: CollisionShape2D

var _dead: bool = false
var _hurt_cd: float = 0.0                     # 接触伤害冷却
var _shoot_cd: float = 1.5                    # 远程攻击冷却
var _knock: Vector2 = Vector2.ZERO            # 击退速度
var _flash: float = 0.0
var _time: float = 0.0
var _wobble_seed: float = 0.0


func setup(kind_: int, floor_num: int) -> void:
	sprite = get_node("Sprite")
	collision = get_node("Collision")
	kind = kind_
	_wobble_seed = randf() * TAU

	# 层数越深，血量/伤害越高
	var hp_scale := 1.0 + 0.22 * (floor_num - 1)
	var dmg_scale := 1.0 + 0.10 * (floor_num - 1)

	match kind:
		Kind.SLIME:
			max_hp = 24.0 * hp_scale
			speed = 72.0 + floor_num * 2.0
			contact_damage = 8.0 * dmg_scale
			radius = 18.0
			sprite.texture = TEX_SLIME
		Kind.BAT:
			max_hp = 14.0 * hp_scale
			speed = 150.0 + floor_num * 4.0
			contact_damage = 6.0 * dmg_scale
			radius = 14.0
			sprite.texture = TEX_BAT
		Kind.MAGE:
			max_hp = 20.0 * hp_scale
			speed = 62.0
			contact_damage = 6.0 * dmg_scale
			projectile_damage = 10.0 * dmg_scale
			radius = 16.0
			sprite.texture = TEX_MAGE
		Kind.BRUTE:
			max_hp = 70.0 * hp_scale
			speed = 50.0
			contact_damage = 16.0 * dmg_scale
			radius = 26.0
			sprite.texture = TEX_BRUTE
		Kind.BOSS:
			max_hp = 280.0 * hp_scale
			speed = 58.0
			contact_damage = 20.0 * dmg_scale
			projectile_damage = 12.0 * dmg_scale
			radius = 36.0
			is_boss = true
			sprite.texture = TEX_BOSS

	hp = max_hp

	# 让贴图大小匹配碰撞半径
	var tex_w: float = float(sprite.texture.get_width())
	sprite.scale = Vector2.ONE * (radius * 2.0 / tex_w)

	# 每个敌人用独立的碰撞形状，半径各不相同
	var shape := CircleShape2D.new()
	shape.radius = radius
	collision.shape = shape

	_shoot_cd = randf_range(1.0, 2.2)
	add_to_group("enemies")


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_time += delta
	_hurt_cd = maxf(_hurt_cd - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	sprite.modulate = Color(3.0, 3.0, 3.0) if _flash > 0.0 else Color.WHITE

	var player = get_tree().get_first_node_in_group("player")
	var move_vel := Vector2.ZERO

	if player != null and player.alive:
		var to_player: Vector2 = player.global_position - global_position
		var dist := to_player.length()
		var dir := to_player / maxf(dist, 0.001)

		match kind:
			Kind.BAT:
				# 蝙蝠：蛇皮走位，路线飘忽
				move_vel = dir.rotated(sin(_time * 7.0 + _wobble_seed) * 0.7) * speed
			Kind.MAGE:
				# 法师：离太远就靠近，太近就后撤，中间距离绕圈并放弹幕
				if dist > 300.0:
					move_vel = dir * speed
				elif dist < 190.0:
					move_vel = -dir * speed
				else:
					move_vel = dir.rotated(PI * 0.5) * (speed * 0.6)
				_shoot_cd -= delta
				if _shoot_cd <= 0.0 and dist < 560.0:
					_shoot_cd = 2.4
					_spawn_projectile(dir)
			Kind.BOSS:
				move_vel = dir * speed
				_shoot_cd -= delta
				if _shoot_cd <= 0.0:
					_shoot_cd = 2.8
					_shoot_spread(dir, 5, 0.28)
			_:
				# 史莱姆 / 蛮兽：直线追击
				move_vel = dir * speed

		# 敌人互相推开，避免全部叠在一个点上
		for other in get_tree().get_nodes_in_group("enemies"):
			if other == self:
				continue
			var d: Vector2 = global_position - other.global_position
			var dd := d.length()
			if dd > 0.01 and dd < radius + other.radius:
				move_vel += d.normalized() * (radius + other.radius - dd) * 8.0

		# 贴身接触伤害
		if dist < radius + 20.0 and _hurt_cd <= 0.0:
			_hurt_cd = 0.8
			player.take_damage(contact_damage)

	_knock = _knock.move_toward(Vector2.ZERO, 1400.0 * delta)
	velocity = move_vel + _knock
	move_and_slide()


## 受到伤害（由挥砍弧光调用），返回实际造成的伤害值
func take_damage(amount: float, knock_dir: Vector2 = Vector2.ZERO, knock_power: float = 0.0) -> float:
	if _dead:
		return 0.0
	hp -= amount
	_flash = 0.1
	_knock += knock_dir * knock_power
	if hp <= 0.0:
		_die()
	return amount


func _die() -> void:
	_dead = true
	remove_from_group("enemies")
	collision.set_deferred("disabled", true)
	died.emit(self)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.5, 0.15), 0.12)
	tw.parallel().tween_property(sprite, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)


func _shoot_spread(dir: Vector2, count: int, spread: float) -> void:
	for i in count:
		var ang := (float(i) - float(count - 1) * 0.5) * spread
		_spawn_projectile(dir.rotated(ang))


func _spawn_projectile(dir: Vector2) -> void:
	if projectile_parent == null:
		return
	var p = PROJECTILE_SCENE.instantiate()
	p.position = global_position + dir * (radius + 8.0)
	p.direction = dir
	p.speed = 260.0
	p.damage = projectile_damage if projectile_damage > 0.0 else contact_damage * 0.8
	projectile_parent.add_child(p)