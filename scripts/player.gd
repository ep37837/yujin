extends CharacterBody3D
## 玩家角色（2.5D）：在 XZ 水平面上移动 / 朝鼠标所指地面方向攻击 / 闪避 / 防御与防反 / 武器招式
##
## 资源：
## - 蓝条 mp：施放「特攻」消耗，会缓慢自动回复
## - 能量 energy：普攻 / 特攻命中敌人积攒，满 100 后可施放「大招」（一次清空）
## 防御：按住防御键进入防御姿态（移速降低），只能挡下「蓝光」攻击；
##       成功格挡后进入短暂的「防反」状态，下一次攻击伤害 ×1.8。

signal hp_changed(hp: float, max_hp: float)
signal mp_changed(mp: float, max_mp: float)
signal energy_changed(energy: float, max_energy: float)
signal died
signal attack_requested(pos: Vector3, yaw: float, range_scale: float, damage: float, is_counter: bool)
signal projectile_requested(origin: Vector3, dir: Vector3, spec: Dictionary)
signal aoe_requested(pos: Vector3, radius: float, damage: float, delay: float, color: Color, is_counter: bool, energy_gain: float)
signal ultimate_requested(weapon_id: String, pos: Vector3, aim_point: Vector3, is_counter: bool, dmg: float)
signal dash_started(pos: Vector3, dir: Vector3, flip: bool)

const Weapons := preload("res://scripts/weapons.gd")
const Fx := preload("res://scripts/fx.gd")

# ---------- 基础属性（由武器的数据表设定，强化道具会在此基础上修改） ----------
@export var max_hp: float = 100.0
@export var damage: float = 12.0
@export var attack_speed: float = 1.6          # 每秒攻击次数
@export var move_speed: float = 5.75           # 米/秒
@export var dash_cooldown_max: float = 0.9     # 闪避冷却（秒）

var max_mp: float = 60.0
var mp: float = 60.0
var mp_regen: float = 4.0                      # 每秒回蓝
const MAX_ENERGY: float = 100.0
var energy: float = 0.0

var hp: float = 100.0
var lifesteal: float = 0.0                     # 吸血比例 0~1
var attack_range_scale: float = 1.0            # 攻击范围倍率（强化用）
var alive: bool = true

# ---------- 海克斯（D 部分）会读写的扩展属性 ----------
var attack_mult: float = 1.0                   # 全部伤害倍率（普攻 / 特攻 / 大招都吃）
var special_mult: float = 1.0                  # 特攻伤害倍率
var ult_mult: float = 1.0                      # 大招伤害倍率
var special_cost_mult: float = 1.0             # 特攻蓝耗倍率
var energy_gain_mult: float = 1.0              # 命中攒能量的倍率
var guard_energy: float = 15.0                 # 格挡成功回复的能量
var counter_mult: float = 1.8                  # 防反伤害倍率（默认 1.8 倍）
var counter_time_max: float = 1.4              # 防反持续时间（秒）
var hp_regen: float = 0.0                      # 每秒回复生命
var kill_heal: float = 0.0                     # 每次击杀回复生命
var coin_mult: float = 1.0                     # 金币获取倍率
var berserk: float = 0.0                       # 残血狂怒：损失全部生命时最多增伤的比例
var revive_charges: int = 0                    # 剩余复活次数（不死鸟之羽）
var damage_taken_mult: float = 1.0             # 受到伤害倍率（局外成长「精钢护甲」）
var weapon_id: String = "sword"
var weapon: Dictionary = {}
var is_guarding: bool = false

const DASH_SPEED: float = 16.5
const DASH_TIME: float = 0.16
const HURT_INVULN: float = 0.35
const SPRITE_HEIGHT: float = 2.35
const GUARD_SLOW: float = 0.45
const GUARD_SUCCESS_INVULN: float = 0.2

var _attack_cd: float = 0.0
var _special_cd: float = 0.0
var _dash_cd: float = 0.0
var _dash_left: float = 0.0
var _dash_dir: Vector3 = Vector3.RIGHT
var _invuln: float = 0.0
var _hurt_flash: float = 0.0
var _counter_time: float = 0.0
var _facing: Vector3 = Vector3.RIGHT
var _combo_idx: int = 0
var _death_tween: Tween = null
#[调试/测试用] 设置后忽略鼠标瞄准，直接使用该方向
var debug_aim: Variant = null

# ---------- 走廊自动行走（房间之间走回廊时由 main.gd 打开：忽略玩家输入，沿走廊直线前进） ----------
var auto_walk: bool = false
var _auto_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
var _auto_speed: float = 6.4

@onready var sprite: Sprite3D = $Sprite
@onready var shadow: MeshInstance3D = $Shadow
const SHADOW_TEX := preload("res://assets/sprites/shadow.png")

# ---------- 3D 主角模型（真 3D 素体 + 金发 / 围巾 / 风衣 / 长剑，取代旧的 Sprite3D 纸片） ----------
const HERO_HEIGHT: float = 2.35
const HERO_YAW_OFFSET: float = 0.0      # 素体正面朝 +Z
var hero: HeroModel = null
var _hero_mode: String = "normal"


func _ready() -> void:
	hp = max_hp
	mp = max_mp
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_to_group("player")
	_setup_sprite()
	_setup_shadow()
	_setup_hero()
	if weapon.is_empty():
		equip_weapon("sword")
	hp_changed.emit(hp, max_hp)


## 开关走廊自动行走：打开后忽略移动/攻击/闪避输入，沿 dir 以 speed 米/秒直线前进（朝向与跑步动画照常）
func set_auto_walk(on: bool, dir: Vector3 = Vector3(0.0, 0.0, -1.0), speed: float = 6.4) -> void:
	auto_walk = on
	if on:
		_auto_dir = Vector3(dir.x, 0.0, dir.z).normalized()
		_auto_speed = speed
		is_guarding = false
		_dash_left = 0.0


## 装配武器：把武器数据表里的基础数值写进玩家属性（开新一局 / 换武器时调用）
func equip_weapon(id: String) -> void:
	weapon_id = id
	weapon = Weapons.get_data(id)
	damage = float(weapon["damage"])
	attack_speed = float(weapon["attack_speed"])
	move_speed = float(weapon["move_speed"])
	_combo_idx = 0
	mp = max_mp
	energy = 0.0
	mp_changed.emit(mp, max_mp)
	energy_changed.emit(energy, MAX_ENERGY)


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


func _setup_shadow() -> void:
	shadow.mesh = make_shadow_mesh(1.4)
	shadow.position = Vector3(0.0, 0.03, 0.0)


## 装配 3D 主角模型；旧的 Sprite3D 留作空节点（隐藏），兼容场景结构
func _setup_hero() -> void:
	sprite.visible = false
	hero = HeroModel.new()
	hero.name = "HeroModel"
	add_child(hero)
	hero.build({"height": HERO_HEIGHT})
	hero.position = Vector3(0.0, 0.0, 0.0)
	hero.rotation.y = atan2(_facing.x, _facing.z) + HERO_YAW_OFFSET
	_hero_mode = "normal"


## 把朝向角度应用到 3D 模型（模型正面 +Z）
func _face_hero(dir: Vector3) -> void:
	if hero == null or dir.length() < 0.001:
		return
	hero.rotation.y = atan2(dir.x, dir.z) + HERO_YAW_OFFSET


func _hero_flip() -> bool:
	return _facing.x < 0.0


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
	_special_cd = maxf(_special_cd - delta, 0.0)
	_dash_cd = maxf(_dash_cd - delta, 0.0)
	_invuln = maxf(_invuln - delta, 0.0)
	_hurt_flash = maxf(_hurt_flash - delta, 0.0)
	_counter_time = maxf(_counter_time - delta, 0.0)

	# 蓝条自动回复
	if mp < max_mp:
		mp = minf(mp + mp_regen * delta, max_mp)
		mp_changed.emit(mp, max_mp)

	# 生命回复（海克斯「生命源泉」等）
	if hp_regen > 0.0 and hp < max_hp:
		hp = minf(hp + hp_regen * delta, max_hp)
		hp_changed.emit(hp, max_hp)

	var iv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(iv.x, 0.0, iv.y)
	if auto_walk:
		dir = _auto_dir

	# ---------- 防御（按住） ----------
	is_guarding = (not auto_walk) and Input.is_action_pressed("guard") and _dash_left <= 0.0

	# ---------- 闪避 ----------
	if (not auto_walk) and Input.is_action_just_pressed("dash") and _dash_cd <= 0.0:
		_dash_dir = dir.normalized() if dir.length() > 0.1 else _facing
		_dash_left = DASH_TIME
		_dash_cd = dash_cooldown_max
		_invuln = maxf(_invuln, DASH_TIME + 0.05)
		dash_started.emit(global_position, _dash_dir, _hero_flip())
		if hero != null:
			hero.play_oneshot("Roll", DASH_TIME + 0.16, 1.25)

	if _dash_left > 0.0:
		_dash_left = maxf(_dash_left - delta, 0.0)
		velocity = _dash_dir * DASH_SPEED
	elif auto_walk:
		velocity = dir * _auto_speed
	else:
		velocity = dir * move_speed * (GUARD_SLOW if is_guarding else 1.0)
	velocity.y = 0.0
	move_and_slide()

	# ---------- 朝向（只根据水平分量左右翻面） ----------
	if _dash_left <= 0.0 and dir.length() > 0.1:
		_facing = dir.normalized()
		sprite.flip_h = _facing.x < 0.0
		_face_hero(_facing)
	# 3D 模型：移动 / 待机 切换跑步与站立动作；翻滚期间不打断
	if hero != null and _dash_left <= 0.0:
		hero.set_locomotion(dir.length() > 0.1)

	# ---------- 受击 / 无敌帧 / 防御 / 防反的视觉反馈 ----------
	var mode := "normal"
	if _invuln > 0.0:
		mode = "invuln"
	elif _hurt_flash > 0.0:
		mode = "hurt"
	elif is_guarding:
		mode = "guard"
	elif _counter_time > 0.0:
		mode = "counter"
	sprite.modulate = _mode_color(mode)
	if hero != null and mode != _hero_mode:
		_hero_mode = mode
		hero.set_state(mode)

	# ---------- 攻击输入（走廊自动行走时不响应） ----------
	if auto_walk:
		return
	if Input.is_action_just_pressed("ultimate") and energy >= MAX_ENERGY:
		_do_ultimate()
	if Input.is_action_just_pressed("special_attack") and _special_cd <= 0.0 and _dash_left <= 0.0:
		_try_special()
	if Input.is_action_pressed("attack") and _attack_cd <= 0.0 and _dash_left <= 0.0:
		_do_normal()


# ================================================================ 瞄准

## 鼠标射线与地面（y = 0）的交点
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


func _aim_dir() -> Vector3:
	if debug_aim != null:
		var a: Vector3 = debug_aim
		a.y = 0.0
		if a.length() > 0.01:
			return a.normalized()
	var aim: Vector3 = _facing
	var pt = _mouse_ground_point()
	if pt != null:
		aim = pt - global_position
		aim.y = 0.0
	if aim.length() < 0.15:
		aim = _facing
	return aim.normalized()


func _aim_point() -> Vector3:
	if debug_aim != null:
		var a: Vector3 = debug_aim
		a.y = 0.0
		if a.length() > 0.01:
			return global_position + a.normalized() * 4.0
	var pt = _mouse_ground_point()
	if pt != null:
		return Vector3(pt.x, 0.0, pt.z)
	return global_position + _facing * 4.0


func _face(aim: Vector3) -> void:
	_facing = aim
	if absf(aim.x) > 0.15:
		sprite.flip_h = aim.x < 0.0
	_face_hero(aim)


func _mode_color(mode: String) -> Color:
	match mode:
		"invuln": return Color(0.75, 0.95, 1.0, 0.55)
		"hurt": return Color(1.0, 0.45, 0.45)
		"guard": return Color(0.55, 0.8, 1.05)
		"counter": return Color(1.0, 0.9, 0.55)
	return Color.WHITE


func _yaw_of(dir: Vector3) -> float:
	return atan2(-dir.z, dir.x)


# ================================================================ 伤害倍率与防反

## 强化加的攻击力相对于武器基础值的倍率（让特攻 / 大招一起成长）
## 海克斯：attack_mult 是通用伤害乘区；berserk 是残血狂怒（血越少伤害越高）
func _dmg_scale() -> float:
	var base: float = maxf(float(weapon.get("damage", 12.0)), 0.01)
	var s: float = damage / base * attack_mult
	if berserk > 0.0:
		var lost: float = clampf(1.0 - hp / maxf(max_hp, 0.01), 0.0, 1.0)
		s *= 1.0 + berserk * lost
	return s


func counter_ready() -> bool:
	return _counter_time > 0.0


func _consume_counter() -> bool:
	if _counter_time > 0.0:
		_counter_time = 0.0
		return true
	return false


# ================================================================ 普攻

func _do_normal() -> void:
	_attack_cd = 1.0 / maxf(attack_speed, 0.1)
	var aim := _aim_dir()
	_face(aim)
	var is_counter := _consume_counter()
	var mult := counter_mult if is_counter else 1.0
	var normal: Dictionary = weapon["normal"]
	var kb_mult := 1.5 if is_counter else 1.0
	# 3D 角色挥剑动作（连段三式轮换；长枪类武器用下劈）
	if hero != null:
		var atk_anims := ["Punch_Jab", "Punch_Cross", "Melee_Hook"]
		var atk_name: String = atk_anims[_combo_idx % atk_anims.size()] if weapon_id == "sword" else "Punch_Cross"
		if weapon_id == "hammer" or weapon_id == "staff":
			atk_name = "Melee_Hook"
		hero.play_oneshot(atk_name, clampf(0.92 / maxf(attack_speed, 0.5), 0.22, 0.45), 1.35)

	match weapon_id:
		"sword":
			var combo: Array = normal["combo"]
			var m: float = float(combo[_combo_idx % combo.size()])
			_combo_idx += 1
			var r: float = float(normal["range"]) * (1.2 if m > 1.0 else 1.0) * attack_range_scale
			attack_requested.emit(global_position + aim * 0.25, _yaw_of(aim), r, damage * m * mult, is_counter)
		"dual":
			attack_requested.emit(global_position + aim * 0.25, _yaw_of(aim), float(normal["range"]) * attack_range_scale, damage * mult, is_counter)
		"hammer":
			attack_requested.emit(global_position + aim * 0.35, _yaw_of(aim), float(normal["range"]) * attack_range_scale, damage * mult, is_counter)
		"bow":
			projectile_requested.emit(global_position, aim, {
				"damage": damage * mult,
				"speed": 18.0, "pierce": 0, "lifetime": 0.95, "radius": 0.28 * attack_range_scale,
				"color": Color(0.62, 1.0, 0.68), "knockback": 4.0 * kb_mult,
				"energy_gain": 8.0, "is_counter": is_counter, "scale": 0.9,
			})
		"staff":
			projectile_requested.emit(global_position, aim, {
				"damage": damage * mult,
				"speed": 13.0, "pierce": 0, "lifetime": 1.3, "radius": 0.32 * attack_range_scale,
				"color": Color(0.8, 0.58, 1.0), "knockback": 3.0 * kb_mult,
				"energy_gain": 8.0, "is_counter": is_counter, "scale": 1.05,
			})


# ================================================================ 特攻（消耗蓝条）

func _try_special() -> void:
	var sp: Dictionary = weapon["special"]
	var cost: float = float(sp["mp"]) * special_cost_mult
	if mp + 0.001 < cost:
		return
	_special_cd = 0.45
	mp = maxf(mp - cost, 0.0)
	mp_changed.emit(mp, max_mp)

	var aim := _aim_dir()
	_face(aim)
	if hero != null:
		hero.play_oneshot("Spell_Simple_Shoot", 0.36, 1.2)
	var is_counter := _consume_counter()
	var mult := counter_mult if is_counter else 1.0
	var kb_mult := 1.5 if is_counter else 1.0
	var sp_dmg: float = float(sp["damage"]) * _dmg_scale() * mult * special_mult

	match weapon_id:
		"sword":
			# 剑气斩：一道可穿透 3 个敌人的远程剑气
			projectile_requested.emit(global_position + aim * 0.5, aim, {
				"damage": sp_dmg,
				"speed": 16.0, "pierce": 3, "lifetime": 0.85, "radius": 0.75,
				"color": Color(0.62, 0.9, 1.0), "knockback": 8.0 * kb_mult,
				"energy_gain": 14.0, "is_counter": is_counter,
				"texture": "res://assets/sprites/slash.png", "pixel_size": 0.022,
			})
		"dual":
			# 突进斩：向前突进 3 米，落点范围斩击
			var start_pos := global_position
			move_and_collide(aim * 3.0)
			global_position.y = 0.0
			_invuln = maxf(_invuln, 0.25)
			dash_started.emit(start_pos, aim, sprite.flip_h)
			aoe_requested.emit(global_position + aim * 0.4, 1.8, sp_dmg, 0.04, Color(0.6, 0.95, 1.0), is_counter, 14.0)
		"bow":
			# 蓄力穿透箭
			projectile_requested.emit(global_position, aim, {
				"damage": sp_dmg,
				"speed": 24.0, "pierce": 6, "lifetime": 0.95, "radius": 0.42,
				"color": Color(0.85, 1.0, 0.85), "knockback": 9.0 * kb_mult,
				"energy_gain": 14.0, "is_counter": is_counter, "scale": 1.5,
			})
		"hammer":
			# 砸地冲击：前方落点圆形震击
			aoe_requested.emit(global_position + aim * 1.9, 2.4, sp_dmg, 0.1, Color(1.0, 0.75, 0.35), is_counter, 14.0)
		"staff":
			# 追踪弹：三枚扇形射出、会自动转向敌人的魔法弹
			for ang in [-0.35, 0.0, 0.35]:
				var d: Vector3 = aim.rotated(Vector3.UP, ang)
				projectile_requested.emit(global_position, d, {
					"damage": sp_dmg,
					"speed": 11.0, "pierce": 0, "lifetime": 1.9, "radius": 0.36,
					"color": Color(1.0, 0.62, 0.9), "knockback": 4.0 * kb_mult,
					"energy_gain": 14.0, "is_counter": is_counter, "homing": 3.6, "scale": 1.25,
				})


# ================================================================ 大招（能量满）

func _do_ultimate() -> void:
	if energy < MAX_ENERGY:
		return
	var is_counter := _consume_counter()
	var mult := counter_mult if is_counter else 1.0
	var dmg: float = float(weapon["ult"]["damage"]) * _dmg_scale() * mult * ult_mult
	energy = 0.0
	energy_changed.emit(energy, MAX_ENERGY)
	_invuln = maxf(_invuln, 0.5)
	var aim := _aim_dir()
	_face(aim)
	ultimate_requested.emit(weapon_id, global_position, _aim_point(), is_counter, dmg)


# ================================================================ 受击 / 防御

## kind: "blue" 可被防御挡下并触发防反；"red" 只能闪避
func take_damage(amount: float, kind: String = "red") -> void:
	if not alive or _invuln > 0.0:
		return
	if is_guarding and kind == "blue":
		_on_guard_success()
		return
	hp = maxf(hp - amount * damage_taken_mult, 0.0)
	_hurt_flash = 0.15
	_invuln = HURT_INVULN
	hp_changed.emit(hp, max_hp)
	if hp <= 0.0:
		if revive_charges > 0:
			_revive()
		else:
			_die()


## 海克斯「不死鸟之羽」：致命伤害时以 50% 生命复活一次
func _revive() -> void:
	revive_charges -= 1
	hp = max_hp * 0.5
	_invuln = 1.5
	_counter_time = 0.0
	if _death_tween != null and _death_tween.is_valid():
		_death_tween.kill()
	_death_tween = null
	sprite.scale = Vector3.ONE
	sprite.modulate = Color.WHITE
	if hero != null:
		hero.scale = Vector3.ONE * hero.model_scale
		hero.rotation_degrees = Vector3.ZERO
		hero.reset_visual()
		_hero_mode = "normal"
	hp_changed.emit(hp, max_hp)
	Fx.popup(self, global_position, "浴火重生！", Color(1.0, 0.72, 0.3), 72)
	Fx.ring_burst(self, Vector3(global_position.x, 0.05, global_position.z), 3.2, Color(1.0, 0.55, 0.25), 0.5, 0.4)
	Fx.shake(self, 0.2)


func _on_guard_success() -> void:
	_counter_time = counter_time_max
	_invuln = maxf(_invuln, GUARD_SUCCESS_INVULN)
	energy = minf(energy + guard_energy, MAX_ENERGY)
	energy_changed.emit(energy, MAX_ENERGY)
	Fx.popup(self, global_position, "格挡!", Color(0.55, 0.85, 1.0), 64)
	Fx.ring_burst(self, Vector3(global_position.x, 0.05, global_position.z), 1.5, Color(0.55, 0.85, 1.0), 0.3, 0.25)
	Fx.shake(self, 0.12)


func heal(amount: float) -> void:
	if not alive:
		return
	hp = minf(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)


## 攻击命中敌人后由判定脚本调用：吸血 + 攒能量（+ 命中回一点蓝）
func on_damage_dealt(amount: float, energy_gain: float = 8.0, mp_gain: float = 2.0) -> void:
	if not alive:
		return
	if lifesteal > 0.0:
		heal(amount * lifesteal)
	if energy_gain > 0.0:
		energy = minf(energy + energy_gain * energy_gain_mult, MAX_ENERGY)
		energy_changed.emit(energy, MAX_ENERGY)
	if mp_gain > 0.0:
		mp = minf(mp + mp_gain, max_mp)
		mp_changed.emit(mp, max_mp)


## 给 HUD 显示闪避冷却用：0 表示已就绪
func dash_ratio() -> float:
	return clampf(_dash_cd / maxf(dash_cooldown_max, 0.01), 0.0, 1.0)


func _die() -> void:
	alive = false
	is_guarding = false
	velocity = Vector3.ZERO
	sprite.modulate = Color.WHITE
	if hero != null:
		hero.play_death()
	died.emit()
	var tw := create_tween()
	_death_tween = tw
	tw.set_parallel(true)
	tw.tween_property(sprite, "scale", Vector3(1.0, 0.12, 1.0), 0.28)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.35)
	if hero != null:
		# 3D 主角：倒地（沿 X 轴翻倒并轻微下沉）
		tw.tween_property(hero, "rotation_degrees:x", 82.0, 0.32).set_ease(Tween.EASE_IN)
		tw.tween_property(hero, "position:y", 0.18 * hero.model_scale, 0.32)