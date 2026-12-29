extends CharacterBody3D
## 敌人（2.5D）：setup(kind, floor) 决定种类与数值，然后自动追击玩家
## 移动与判定在 XZ 水平面上进行，外观用朝向相机的 Sprite3D 精灵。

signal died(enemy)

enum Kind { SLIME, BAT, MAGE, BRUTE, BOSS }

const TEX_SLIME := preload("res://assets/sprites/enemy_slime.png")
const TEX_BAT := preload("res://assets/sprites/enemy_bat.png")
const TEX_MAGE := preload("res://assets/sprites/enemy_mage.png")
const TEX_BRUTE := preload("res://assets/sprites/enemy_brute.png")
const TEX_BOSS := preload("res://assets/sprites/enemy_boss.png")
const SHADOW_TEX := preload("res://assets/sprites/shadow.png")
const PROJECTILE_SCENE := preload("res://scenes/projectile.tscn")

# 所有速度/距离单位：米（原 2D 的 40 像素 = 1 米）
var kind: int = Kind.SLIME
var max_hp: float = 20.0
var hp: float = 20.0
var speed: float = 1.8
var contact_damage: float = 8.0
var projectile_damage: float = 0.0
var radius: float = 0.45
var sprite_height: float = 1.1
var is_boss: bool = false
var projectile_parent: Node = null            # 弹幕生成到哪里（由 main 赋值）

var sprite: Sprite3D
var collision: CollisionShape3D
var shadow: MeshInstance3D

var _dead: bool = false
var _hurt_cd: float = 0.0                     # 接触伤害冷却
var _shoot_cd: float = 1.5                    # 远程攻击冷却
var _knock: Vector3 = Vector3.ZERO            # 击退速度
var _flash: float = 0.0
var _time: float = 0.0
var _wobble_seed: float = 0.0


func setup(kind_: int, floor_num: int) -> void:
	sprite = get_node("Sprite")
	collision = get_node("Collision")
	shadow = get_node("Shadow")
	kind = kind_
	_wobble_seed = randf() * TAU
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

	# 层数越深，血量/伤害越高
	var hp_scale := 1.0 + 0.22 * (floor_num - 1)
	var dmg_scale := 1.0 + 0.10 * (floor_num - 1)

	match kind:
		Kind.SLIME:
			max_hp = 24.0 * hp_scale
			speed = 1.8 + floor_num * 0.05
			contact_damage = 8.0 * dmg_scale
			radius = 0.45
			sprite_height = 1.45
			sprite.texture = TEX_SLIME
		Kind.BAT:
			max_hp = 14.0 * hp_scale
			speed = 3.75 + floor_num * 0.1
			contact_damage = 6.0 * dmg_scale
			radius = 0.35
			sprite_height = 1.25
			sprite.texture = TEX_BAT
		Kind.MAGE:
			max_hp = 20.0 * hp_scale
			speed = 1.55
			contact_damage = 6.0 * dmg_scale
			projectile_damage = 10.0 * dmg_scale
			radius = 0.4
			sprite_height = 2.05
			sprite.texture = TEX_MAGE
		Kind.BRUTE:
			max_hp = 70.0 * hp_scale
			speed = 1.25
			contact_damage = 16.0 * dmg_scale
			radius = 0.65
			sprite_height = 2.55
			sprite.texture = TEX_BRUTE
		Kind.BOSS:
			max_hp = 280.0 * hp_scale
			speed = 1.45
			contact_damage = 20.0 * dmg_scale
			projectile_damage = 12.0 * dmg_scale
			radius = 0.9
			sprite_height = 3.5
			is_boss = true
			sprite.texture = TEX_BOSS

	hp = max_hp

	# 精灵：始终朝向相机，脚底贴地，高度按种类设定
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.double_sided = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex_h: float = float(sprite.texture.get_height())
	sprite.pixel_size = sprite_height / maxf(tex_h, 1.0)
	sprite.position = Vector3(0.0, sprite_height * 0.5, 0.0)

	# 脚下阴影，大小跟着体型走
	shadow.mesh = _make_shadow_mesh(radius * 3.0)
	shadow.position = Vector3(0.0, 0.03, 0.0)

	# 每个敌人用独立的碰撞圆柱，半径各不相同
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 1.8
	collision.shape = shape
	collision.position = Vector3(0.0, 0.9, 0.0)

	_shoot_cd = randf_range(1.0, 2.2)
	add_to_group("enemies")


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


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_time += delta
	_hurt_cd = maxf(_hurt_cd - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	sprite.modulate = Color(3.0, 3.0, 3.0) if _flash > 0.0 else Color.WHITE

	var player = get_tree().get_first_node_in_group("player")
	var move_vel := Vector3.ZERO

	if player != null and player.alive:
		var to_player: Vector3 = player.global_position - global_position
		to_player.y = 0.0
		var dist := to_player.length()
		var dir := to_player / maxf(dist, 0.001)

		match kind:
			Kind.BAT:
				# 蝙蝠：蛇皮走位，路线飘忽
				move_vel = dir.rotated(Vector3.UP, sin(_time * 7.0 + _wobble_seed) * 0.7) * speed
			Kind.MAGE:
				# 法师：离太远就靠近，太近就后撤，中间距离绕圈并放弹幕
				if dist > 7.5:
					move_vel = dir * speed
				elif dist < 4.75:
					move_vel = -dir * speed
				else:
					move_vel = dir.rotated(Vector3.UP, PI * 0.5) * (speed * 0.6)
				_shoot_cd -= delta
				if _shoot_cd <= 0.0 and dist < 14.0:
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
			var d: Vector3 = global_position - other.global_position
			d.y = 0.0
			var dd := d.length()
			if dd > 0.01 and dd < radius + other.radius:
				move_vel += d.normalized() * (radius + other.radius - dd) * 8.0

		# 贴身接触伤害
		if dist < radius + 0.5 and _hurt_cd <= 0.0:
			_hurt_cd = 0.8
			player.take_damage(contact_damage)

	_knock = _knock.move_toward(Vector3.ZERO, 35.0 * delta)
	velocity = move_vel + _knock
	velocity.y = 0.0
	move_and_slide()


## 受到伤害（由挥砍弧光调用），返回实际造成的伤害值
func take_damage(amount: float, knock_dir: Vector3 = Vector3.ZERO, knock_power: float = 0.0) -> float:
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
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3(1.4, 0.12, 1.4), 0.12)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(queue_free)


func _shoot_spread(dir: Vector3, count: int, spread: float) -> void:
	for i in count:
		var ang := (float(i) - float(count - 1) * 0.5) * spread
		_spawn_projectile(dir.rotated(Vector3.UP, ang))


func _spawn_projectile(dir: Vector3) -> void:
	if projectile_parent == null:
		return
	var p = PROJECTILE_SCENE.instantiate()
	p.position = global_position + dir * (radius + 0.2)
	p.position.y = 0.8
	p.direction = dir
	p.speed = 6.5
	p.damage = projectile_damage if projectile_damage > 0.0 else contact_damage * 0.8
	projectile_parent.add_child(p)