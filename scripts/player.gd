extends CharacterBody3D
## 玩家角色（2.5D）：在 XZ 水平面上移动 / 朝鼠标所指的地面方向挥砍 / 闪避（带无敌帧）/ 受伤与死亡
## 角色外观用 Sprite3D 朝向相机（公告板），移动与判定全部在 3D 场景里完成。

signal hp_changed(hp: float, max_hp: float)
signal died
signal attack_requested(pos: Vector3, yaw: float, dmg: float, range_scale: float)
signal dash_started(pos: Vector3, dir: Vector3, flip: bool)

# ---------- 基础属性（强化道具会修改这些值，整局保留） ----------
# 单位：米（原 2D 的 40 像素 = 1 米）
@export var max_hp: float = 100.0
@export var damage: float = 12.0
@export var attack_speed: float = 1.6          # 每秒攻击次数
@export var move_speed: float = 5.75           # 米/秒（原 230 像素/秒）
@export var dash_cooldown_max: float = 0.9     # 闪避冷却（秒）

var hp: float = 100.0
var lifesteal: float = 0.0                     # 吸血比例 0~1
var attack_range_scale: float = 1.0            # 攻击范围倍率
var alive: bool = true

const DASH_SPEED: float = 16.5                 # 米/秒（原 660 像素/秒）
const DASH_TIME: float = 0.16
const HURT_INVULN: float = 0.35                # 受击后的短暂无敌
const SPRITE_HEIGHT: float = 2.35              # 精灵在世界里的高度（米）

var _attack_cd: float = 0.0
var _dash_cd: float = 0.0
var _dash_left: float = 0.0
var _dash_dir: Vector3 = Vector3.RIGHT
var _invuln: float = 0.0
var _hurt_flash: float = 0.0
var _facing: Vector3 = Vector3.RIGHT

@onready var sprite: Sprite3D = $Sprite
@onready var shadow: MeshInstance3D = $Shadow
const SHADOW_TEX := preload("res://assets/sprites/shadow.png")


func _ready() -> void:
	hp = max_hp
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_to_group("player")
	_setup_sprite()
	_setup_shadow()
	hp_changed.emit(hp, max_hp)


## 让精灵始终朝向相机，并让脚底正好落在角色原点（地面）上
func _setup_sprite() -> void:
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.double_sided = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex_h: float = float(sprite.texture.get_height())
	sprite.pixel_size = SPRITE_HEIGHT / maxf(tex_h, 1.0)
	sprite.position = Vector3(0.0, SPRITE_HEIGHT * 0.5, 0.0)


## 脚下的一块贴地圆形阴影（假的投影，Sprite3D 没法投射真实阴影）
func _setup_shadow() -> void:
	shadow.mesh = make_shadow_mesh(1.4)
	shadow.position = Vector3(0.0, 0.03, 0.0)


static func make_shadow_mesh(size: float) -> QuadMesh:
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
	if not alive:
		return
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_invuln = maxf(_invuln - delta, 0.0)
	_hurt_flash = maxf(_hurt_flash - delta, 0.0)

	var iv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(iv.x, 0.0, iv.y)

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
	velocity.y = 0.0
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


## 鼠标射线与地面（y = 0）的交点，用于把鼠标位置换算成世界里的瞄准点
func _mouse_ground_point() -> Variant:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return null
	var mouse := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mouse)
	var ray_dir := cam.project_ray_normal(mouse)
	if absf(ray_dir.y) < 0.0001:
		return null
	var t := -from.y / ray_dir.y
	if t < 0.0:
		return null
	return from + ray_dir * t


func _attack() -> void:
	_attack_cd = 1.0 / maxf(attack_speed, 0.1)
	# 朝鼠标所指的地面位置挥砍；拿不到时退回到移动朝向
	var aim: Vector3 = _facing
	var pt = _mouse_ground_point()
	if pt != null:
		aim = pt - global_position
		aim.y = 0.0
	if aim.length() < 0.15:
		aim = _facing
	aim = aim.normalized()
	_facing = aim
	if absf(aim.x) > 0.15:
		sprite.flip_h = aim.x < 0.0
	# 3D 里绕 Y 轴旋转：让挥砍的局部 +X 轴对准瞄准方向
	var yaw := atan2(-aim.z, aim.x)
	attack_requested.emit(global_position + aim * 0.25, yaw, damage, attack_range_scale)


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
	velocity = Vector3.ZERO
	sprite.modulate = Color.WHITE
	died.emit()
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(sprite, "scale", Vector3(1.0, 0.12, 1.0), 0.28)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.35)