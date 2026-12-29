extends CharacterBody2D
## 玩家角色：移动 / 朝鼠标方向挥砍 / 闪避（带无敌帧）/ 受伤与死亡

signal hp_changed(hp: float, max_hp: float)
signal died
signal attack_requested(pos: Vector2, rot: float, dmg: float, range_scale: float)
signal dash_started(pos: Vector2, dir: Vector2, flip: bool)

# ---------- 基础属性（强化道具会修改这些值，整局保留） ----------
@export var max_hp: float = 100.0
@export var damage: float = 12.0
@export var attack_speed: float = 1.6          # 每秒攻击次数
@export var move_speed: float = 230.0
@export var dash_cooldown_max: float = 0.9     # 闪避冷却（秒）

var hp: float = 100.0
var lifesteal: float = 0.0                     # 吸血比例 0~1
var attack_range_scale: float = 1.0            # 攻击范围倍率
var alive: bool = true

const DASH_SPEED: float = 660.0
const DASH_TIME: float = 0.16
const HURT_INVULN: float = 0.35                # 受击后的短暂无敌

var _attack_cd: float = 0.0
var _dash_cd: float = 0.0
var _dash_left: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _invuln: float = 0.0
var _hurt_flash: float = 0.0
var _facing: Vector2 = Vector2.RIGHT

@onready var sprite: Sprite2D = $Sprite


func _ready() -> void:
	hp = max_hp
	add_to_group("player")
	hp_changed.emit(hp, max_hp)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_invuln = maxf(_invuln - delta, 0.0)
	_hurt_flash = maxf(_hurt_flash - delta, 0.0)

	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")

	# ---------- 闪避 ----------
	if Input.is_action_just_pressed("dash") and _dash_cd <= 0.0:
		_dash_dir = dir.normalized() if dir.length() > 0.1 else _facing
		_dash_left = DASH_TIME
		_dash_cd = dash_cooldown_max
		_invuln = maxf(_invuln, DASH_TIME + 0.05)
		dash_started.emit(global_position, _dash_dir, sprite.flip_h)

	if _dash_left > 0.0:
		_dash_left = maxf(_dash_left - delta, 0.0)
		velocity = _dash_dir * DASH_SPEED
	else:
		velocity = dir * move_speed

	move_and_slide()

	# ---------- 朝向（只根据水平分量左右翻面） ----------
	if _dash_left <= 0.0 and dir.length() > 0.1:
		_facing = dir.normalized()
		if absf(_facing.x) > 0.15:
			sprite.flip_h = _facing.x < 0.0

	# ---------- 受击 / 无敌帧的视觉反馈 ----------
	if _invuln > 0.0:
		sprite.modulate = Color(0.75, 0.95, 1.0, 0.55)
	elif _hurt_flash > 0.0:
		sprite.modulate = Color(1.0, 0.45, 0.45)
	else:
		sprite.modulate = Color.WHITE

	# ---------- 攻击（按住可连续攻击） ----------
	if Input.is_action_pressed("attack") and _attack_cd <= 0.0:
		_attack()


func _attack() -> void:
	_attack_cd = 1.0 / maxf(attack_speed, 0.1)
	# 朝鼠标位置挥砍；鼠标几乎贴着角色时改用移动朝向
	var aim := get_global_mouse_position() - global_position
	if aim.length() < 6.0:
		aim = _facing
	aim = aim.normalized()
	_facing = aim
	if absf(aim.x) > 0.15:
		sprite.flip_h = aim.x < 0.0
	attack_requested.emit(global_position + aim * 10.0, aim.angle(), damage, attack_range_scale)


func take_damage(amount: float) -> void:
	if not alive or _invuln > 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	_hurt_flash = 0.15
	_invuln = HURT_INVULN
	hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		_die()


func heal(amount: float) -> void:
	if not alive:
		return
	hp = minf(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)


## 攻击命中后由挥砍弧光调用，用于吸血类强化
func on_damage_dealt(amount: float) -> void:
	if lifesteal > 0.0 and alive:
		heal(amount * lifesteal)


## 给 HUD 显示闪避冷却用：0 表示已就绪
func dash_ratio() -> float:
	return clampf(_dash_cd / maxf(dash_cooldown_max, 0.01), 0.0, 1.0)


func _die() -> void:
	alive = false
	velocity = Vector2.ZERO
	sprite.modulate = Color.WHITE
	died.emit()
	var tw := create_tween()
	tw.tween_property(sprite, "rotation", deg_to_rad(80.0), 0.3)
	tw.parallel().tween_property(sprite, "modulate:a", 0.0, 0.35)