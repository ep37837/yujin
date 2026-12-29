extends CharacterBody3D
## 敌人（2.5D）：setup(kind, floor) 决定种类与数值，然后自动追击玩家
## 攻击采用状态机：CHASE（追击）→ WINDUP（蓄力，身上闪红/蓝光并出现提示圈）→ STRIKE（出招）→ RECOVER（后摇）→ CHASE
## 每种敌人都有至少一种「红光」攻击（只能闪避）和一种「蓝光」攻击（可以防御挡下并防反）。
## 移动与判定在 XZ 水平面上进行；外观优先用 3D 模型（assets/models/enemies/<kind>.glb，
## 可转向 + 骨骼动画 + 统一着色），模型缺失时自动回退到朝向相机的 Sprite3D 精灵。

signal died(enemy)

enum Kind { SLIME, BAT, MAGE, BRUTE, BOSS }
enum State { CHASE, WINDUP, STRIKE, RECOVER }

const WorldData := preload("res://scripts/world_data.gd")
const TEX_SLIME := preload("res://assets/sprites/enemy_slime.png")
const TEX_BAT := preload("res://assets/sprites/enemy_bat.png")
const TEX_MAGE := preload("res://assets/sprites/enemy_mage.png")
const TEX_BRUTE := preload("res://assets/sprites/enemy_brute.png")
const TEX_BOSS := preload("res://assets/sprites/enemy_boss.png")
const SHADOW_TEX := preload("res://assets/sprites/shadow.png")
const PROJECTILE_SCENE := preload("res://scenes/projectile.tscn")
const Fx := preload("res://scripts/fx.gd")

# ---------- 怪物 3D 模型（暂定占位模型，替换见 assets/models/enemies/README.txt） ----------
const MODEL_DIR := "res://assets/models/enemies/"
const MODEL_NAMES := ["slime", "bat", "mage", "brute", "boss"]   # 下标对应 Kind 枚举
const MODEL_FIT_PATH := "res://assets/models/enemies/model_fit.json"   # 模型真实尺寸标定（tools/model_fit.gd 生成）
const MODEL_SHADER := preload("res://assets/shaders/enemy_model.gdshader")
# glb 里原本是朝 +Z 还是 -Z：模型根绕 Y 轴的额外偏转（0 表示模型自带朝向就是 +Z）
const MODEL_YAW_OFFSET := 0.0

static var _model_fit: Dictionary = {}
static var _model_fit_loaded: bool = false

const COLOR_RED := Color(1.0, 0.28, 0.28)
const COLOR_BLUE := Color(0.35, 0.7, 1.0)

# 所有速度/距离单位：米（原 2D 的 40 像素 = 1 米）
var kind: int = Kind.SLIME
var max_hp: float = 20.0
var hp: float = 20.0
var speed: float = 1.8
var contact_damage: float = 8.0
var projectile_damage: float = 0.0
var radius: float = 0.45
var sprite_height: float = 1.45
var is_boss: bool = false
var is_miniboss: bool = false                   # 小 BOSS（每小层末尾 BOSS 房，精英强化）
var is_big_boss: bool = false                   # 大 BOSS（每大层第 3 小层末尾 BOSS 房）
var display_name: String = ""                   # 显示名（BOSS 用，普通怪为空）
var tint: Color = Color.WHITE                   # 主题染色（乘在精灵颜色上）
var projectile_parent: Node = null            # 弹幕生成到哪里（由 main 赋值）

var sprite: Sprite3D
var collision: CollisionShape3D
var shadow: MeshInstance3D

# ---------- 3D 模型外观（using_model = false 时走上面的 sprite 贴图） ----------
var using_model: bool = false
var model_root: Node3D = null               # 模型容器（朝向由它的 rotation.y 控制）
var model_inst: Node3D = null               # 实例化出来的 glb 根节点（负责缩放与居中偏移）
var anim_player: AnimationPlayer = null
var model_mats: Array[ShaderMaterial] = []  # 每个 surface 一个独立材质，用于主题染色 / 闪白 / 红蓝脉冲
var anim_map: Dictionary = {}               # 逻辑动作 idle/move/attack/hurt/death/jump → glb 里的动画名
var _cur_anim: String = ""
var _model_normalized: bool = false
var _model_top_y: float = 0.0               # 归一化后模型实际顶端高度（给名字标签用）
var theme_idx: int = 0                       # 所属大层主题（0 王都 / 1 精灵之森 / 2 矮人国 / 3 女巫谷 / 4 魔王城）

# ---------- 攻击状态机（外部可读，测试与调试用） ----------
var state: int = State.CHASE
var attack_color: String = ""                 # 本次攻击的闪光颜色："red" / "blue"
var attack_name: String = ""
var strikes_done: int = 0                     # 出招次数（统计用）

var _attack_def: Dictionary = {}
var _state_t: float = 0.0
var _attack_cd: float = 1.2
var _next_color: String = "blue"
var _strike_dir: Vector3 = Vector3.RIGHT
var _target_pos: Vector3 = Vector3.ZERO
var _struck: bool = false

var _dead: bool = false
var _knock: Vector3 = Vector3.ZERO            # 击退速度
var _flash: float = 0.0
var _time: float = 0.0
var _wobble_seed: float = 0.0
var _hurt_t: float = 0.0
var _facing: Vector3 = Vector3(0.0, 0.0, 1.0)   # 模型当前希望朝向的方向（XZ 平面）


## opts（可空）：{"tint": Color 主题染色, "elite": true 小BOSS, "big_boss": true 大BOSS, "name": String 显示名}
func setup(kind_: int, floor_num: int, opts: Dictionary = {}) -> void:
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

	# ---------- 主题染色 / 小BOSS / 大BOSS 强化 ----------
	tint = opts.get("tint", Color.WHITE)
	display_name = String(opts.get("name", ""))
	theme_idx = clampi(WorldData.layer_index(floor_num) - 1, 0, WorldData.THEMES_TOTAL - 1)
	if opts.get("elite", false):
		is_miniboss = true
		max_hp *= 2.6
		contact_damage *= 1.25
		projectile_damage *= 1.25
		speed *= 1.05
		radius *= 1.2
		sprite_height *= 1.25
	if opts.get("big_boss", false):
		is_boss = true
		is_big_boss = true
		max_hp *= 2.4
		contact_damage *= 1.35
		projectile_damage *= 1.35
		radius *= 1.25
		sprite_height *= 1.2

	hp = max_hp

	# 外观：优先 3D 模型（真网格 + 骨骼动画），没有模型文件就回退到 Sprite3D 精灵
	using_model = _setup_model()
	if using_model:
		sprite.visible = false
	else:
		sprite.visible = true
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

	# 状态机初始值
	state = State.CHASE
	attack_color = ""
	_next_color = "blue" if randf() < 0.5 else "red"
	_attack_cd = randf_range(0.7, 1.4)
	strikes_done = 0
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


# ================================================================ 3D 模型外观

func _ready() -> void:
	# setup() 通常在 add_child 之前调用；这里进树后再算包围盒做归一化（需要全局变换）
	if using_model and not _model_normalized:
		_normalize_model()


## 加载并挂载本种类的 3D 模型；返回 false 表示没有模型（调用方回退到 Sprite3D）
func _setup_model() -> bool:
	# 王国大 BOSS「堕落骑士」：用 3D 主角素体的黑甲版（角盔 / 肩甲 / 披风 / 发光巨剑）
	if is_big_boss and display_name.contains("堕落骑士"):
		return _setup_fallen_knight()
	# 其余所有怪物：按大层主题与种类逐层建模的专属 3D 造型（MonsterArt，自带动画与材质）
	if _setup_custom_monster():
		return true
	var path: String = MODEL_DIR + MODEL_NAMES[kind] + ".glb"
	if not ResourceLoader.exists(path):
		return false
	var packed = load(path)
	if packed == null or not (packed is PackedScene):
		return false
	var inst: Node = (packed as PackedScene).instantiate()
	if inst == null:
		return false
	if not (inst is Node3D):
		inst.queue_free()
		return false

	model_root = Node3D.new()
	model_root.name = "Model"
	add_child(model_root)
	model_inst = inst as Node3D
	model_root.add_child(model_inst)

	# 找动画播放器（glb 导入后通常是根场景下的 AnimationPlayer）
	anim_player = _find_anim_player(model_inst)
	if anim_player != null:
		_build_anim_map()
		# 循环动作设为循环播放（导入默认是不循环）
		for key in ["idle", "move"]:
			var an: String = String(anim_map.get(key, ""))
			if an != "":
				var a: Animation = anim_player.get_animation(an)
				if a != null:
					a.loop_mode = Animation.LOOP_LINEAR

	return true


## 逐层主题怪物：MonsterArt 程序化建模（体型按最终 sprite_height，含精英/大BOSS 放大）
func _setup_custom_monster() -> bool:
	var art := MonsterArt.new()
	art.name = "MonsterArt"
	model_root = Node3D.new()
	model_root.name = "Model"
	add_child(model_root)
	model_root.add_child(art)
	art.build(theme_idx, kind, {
		"height": sprite_height,
		"elite": is_miniboss,
		"big_boss": is_big_boss,
		"name": display_name,
	})
	model_inst = art
	anim_player = art.ap
	model_mats.clear()
	for m in art.mats:
		model_mats.append(m)
	anim_map = {
		"idle": "idle", "move": "move", "attack": "attack",
		"hurt": "hurt", "death": "death", "jump": "",
	}
	_model_top_y = sprite_height
	_model_normalized = true
	_cur_anim = ""
	return art.mats.size() > 0 and anim_player != null


## 堕落骑士：HeroModel 黑甲版，直接按 sprite_height 设定身高，不走 glb 归一化流程
func _setup_fallen_knight() -> bool:
	model_root = Node3D.new()
	model_root.name = "Model"
	add_child(model_root)
	var hero := HeroModel.new()
	hero.name = "FallenKnight"
	model_root.add_child(hero)
	hero.build({"armor_mode": true, "full_helm": true, "height": sprite_height})
	model_inst = hero
	anim_player = hero.ap
	anim_map = {
		"idle": "Idle", "move": "Jog_Fwd", "attack": "Punch_Cross",
		"hurt": "Hit_Chest", "death": "Death01", "jump": "",
	}
	model_mats.clear()
	for m in hero.mats:
		model_mats.append(m)
	_model_top_y = sprite_height
	_model_normalized = true
	_cur_anim = ""
	return true


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null


## 按名称后缀匹配 glb 自带的动作（Quaternius 包：CharacterArmature|Idle 等）
func _build_anim_map() -> void:
	anim_map.clear()
	anim_map["idle"] = _pick_anim(["idle"])
	anim_map["move"] = _pick_anim(["walk", "fast_flying", "run", "fly"])
	anim_map["attack"] = _pick_anim(["bite_front", "punch", "headbutt", "attack"])
	anim_map["hurt"] = _pick_anim(["hitrecieve", "hitreact", "hurt"])
	anim_map["death"] = _pick_anim(["death"])
	anim_map["jump"] = _pick_anim(["jump"])


func _pick_anim(keys: Array) -> String:
	if anim_player == null:
		return ""
	var names: Array = anim_player.get_animation_list()
	# 先精确匹配「|后缀」，再宽松包含匹配
	for key in keys:
		for n in names:
			var low := String(n).to_lower()
			if low == String(key) or low.ends_with("|" + String(key)):
				return String(n)
	for key in keys:
		for n in names:
			var low2 := String(n).to_lower()
			if low2.contains(String(key)):
				return String(n)
	return ""


## 把模型每个表面的材质替换成项目统一 shader（保留原底色 → 可整体染色 / 闪白 / 红蓝脉冲）
func _convert_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var base_col := Color.WHITE
				var tex: Texture2D = null
				var src = mi.get_active_material(s)
				if src is BaseMaterial3D:
					base_col = (src as BaseMaterial3D).albedo_color
					tex = (src as BaseMaterial3D).albedo_texture
				var sm := ShaderMaterial.new()
				sm.shader = MODEL_SHADER
				sm.set_shader_parameter("base_color", base_col)
				sm.set_shader_parameter("tint", Color.WHITE)
				sm.set_shader_parameter("state_color", Color.WHITE)
				sm.set_shader_parameter("glow", 0.0)
				if tex != null:
					sm.set_shader_parameter("use_texture", true)
					sm.set_shader_parameter("albedo_tex", tex)
				mi.set_surface_override_material(s, sm)
				model_mats.append(sm)
	for c in node.get_children():
		_convert_materials(c)


## 进树后按真实渲染尺寸把模型缩放到 sprite_height、脚底贴地、XZ 居中。
## 尺寸优先取 model_fit.json（tools/model_fit.gd 用正交渲染 + 像素包围盒标定，能正确处理蒙皮摆动）；
## 没有标定数据时退回引擎包围盒粗略估算（替换模型后建议重新跑一次 tools/model_fit.gd）。
func _normalize_model() -> void:
	_model_normalized = true
	if model_inst == null:
		return
	# 1) 先换材质（材质替换不影响几何）
	_convert_materials(model_inst)
	var s: float = 0.0
	var offset := Vector3.ZERO
	var fit: Dictionary = _get_model_fit(MODEL_NAMES[kind])
	if not fit.is_empty() and float(fit.get("width", 0.0)) > 0.0001 and float(fit.get("height", 0.0)) > 0.0001:
		# 2a) 用标定数据：最长边对齐 sprite_height
		var fw: float = float(fit["width"])
		var fh: float = float(fit["height"])
		s = sprite_height / maxf(fw, fh)
		var cx: float = (float(fit.get("left", 0.0)) + float(fit.get("right", 0.0))) * 0.5
		offset = Vector3(-cx * s, -float(fit.get("bottom", 0.0)) * s, 0.0)
		_model_top_y = fh * s
	else:
		# 2b) 兜底：引擎包围盒（MeshInstance3D.get_aabb()，含蒙皮）
		var inv: Transform3D = global_transform.affine_inverse()
		var combined := AABB()
		var first := true
		for mi in _model_meshes(model_inst):
			if mi.mesh == null:
				continue
			var wa: AABB = inv * (mi.global_transform * mi.get_aabb())
			if first:
				combined = wa
				first = false
			else:
				combined = combined.merge(wa)
		if first or combined.size.x <= 0.0001 or combined.size.y <= 0.0001:
			return
		var max_dim: float = maxf(maxf(combined.size.x, combined.size.y), combined.size.z)
		s = sprite_height / maxf(max_dim, 0.001)
		var center: Vector3 = combined.position + combined.size * 0.5
		offset = Vector3(-center.x * s, -combined.position.y * s, -center.z * s)
		_model_top_y = combined.size.y * s
	if s <= 0.0:
		return
	model_inst.scale = Vector3.ONE * s
	model_inst.position = offset
	model_root.rotation.y = MODEL_YAW_OFFSET


static func _get_model_fit(key: String) -> Dictionary:
	if not _model_fit_loaded:
		_model_fit_loaded = true
		if FileAccess.file_exists(MODEL_FIT_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(MODEL_FIT_PATH))
			if parsed is Dictionary:
				_model_fit = parsed
	return _model_fit.get(key, {})


func _model_meshes(node: Node, out: Array = []) -> Array:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_model_meshes(c, out)
	return out


## 模型实际顶端高度（Sprite 回退时就是 sprite_height），给头顶名字标签定位用
func top_y() -> float:
	if using_model:
		return _model_top_y if _model_top_y > 0.0 else sprite_height
	return sprite_height


func _play_anim_direct(key: String, blend: float = 0.1) -> void:
	if anim_player == null:
		return
	var an: String = String(anim_map.get(key, ""))
	if an == "":
		return
	_cur_anim = an
	anim_player.play(an, blend)
	if key == "death" or key == "hurt":
		# 一次性动作：不循环，从头播放
		if anim_player.has_animation(an):
			anim_player.seek(0.0, true)


func _set_anim(key: String) -> void:
	if anim_player == null:
		return
	var an: String = String(anim_map.get(key, ""))
	if an == "" or an == _cur_anim:
		return
	_cur_anim = an
	anim_player.play(an, 0.15)


## 按当前状态机切换动作：受击 > 蓄力/出招 > 后摇待机 > 追击（移动 / 待机）
func _update_anim(delta: float) -> void:
	if anim_player == null or _dead:
		return
	_hurt_t = maxf(_hurt_t - delta, 0.0)
	if _hurt_t > 0.0:
		_set_anim("hurt")
	elif state == State.WINDUP or state == State.STRIKE:
		_set_anim("attack")
	elif state == State.RECOVER:
		_set_anim("idle")
	else:
		var moving: bool = velocity.length() > 0.2 or _knock.length() > 0.4
		_set_anim("move" if moving else "idle")


## 让模型绕 Y 轴平滑转向目标方向（3D 模型不再像纸片那样永远正对相机）
func _update_facing(delta: float) -> void:
	if model_root == null:
		return
	var d: Vector3 = _facing
	if d.length() < 0.001:
		return
	var target: float = atan2(d.x, d.z) + MODEL_YAW_OFFSET
	model_root.rotation.y = lerp_angle(model_root.rotation.y, target, clampf(10.0 * delta, 0.0, 1.0))


# ================================================================ 攻击表

## 每种敌人的红 / 蓝两种攻击配置
## type：melee=前方扇形近战；shoot=发射弹幕；lunge=直线冲撞；leap=跃向目标点后范围砸击
func _attack_table() -> Dictionary:
	match kind:
		Kind.SLIME:
			return {
				"red": {"name": "跃击", "windup": 0.7, "strike": 0.38, "recover": 0.65, "type": "leap", "radius": 1.75, "dmg_mult": 1.5, "range": 9.0},
				"blue": {"name": "冲撞", "windup": 0.45, "strike": 0.32, "recover": 0.55, "type": "lunge", "radius": 0.95, "dmg_mult": 1.0, "dist": 4.0, "range": 8.0},
			}
		Kind.BAT:
			return {
				"red": {"name": "俯冲", "windup": 0.5, "strike": 0.3, "recover": 0.5, "type": "lunge", "radius": 0.85, "dmg_mult": 1.2, "dist": 4.5, "range": 10.0},
				"blue": {"name": "音波", "windup": 0.5, "strike": 0.18, "recover": 0.5, "type": "shoot", "count": 1, "spread": 0.0, "dmg_mult": 0.9, "range": 14.0},
			}
		Kind.MAGE:
			return {
				"blue": {"name": "奥术弹", "windup": 0.6, "strike": 0.18, "recover": 0.6, "type": "shoot", "count": 1, "spread": 0.0, "dmg_mult": 1.0, "range": 15.0},
				"red": {"name": "暗影连弹", "windup": 0.85, "strike": 0.22, "recover": 0.7, "type": "shoot", "count": 3, "spread": 0.22, "dmg_mult": 0.8, "range": 15.0},
			}
		Kind.BRUTE:
			return {
				"blue": {"name": "横扫", "windup": 0.65, "strike": 0.22, "recover": 0.75, "type": "melee", "reach": 2.9, "arc": 1.15, "dmg_mult": 1.3, "range": 5.5},
				"red": {"name": "跳砸", "windup": 0.85, "strike": 0.32, "recover": 0.85, "type": "leap", "radius": 2.2, "dmg_mult": 1.7, "range": 9.0},
			}
		Kind.BOSS:
			return {
				"blue": {"name": "星陨弹幕", "windup": 0.75, "strike": 0.22, "recover": 0.75, "type": "shoot", "count": 5, "spread": 0.28, "dmg_mult": 1.0, "range": 18.0},
				"red": {"name": "暗影冲锋", "windup": 0.9, "strike": 0.45, "recover": 0.9, "type": "lunge", "radius": 1.4, "dmg_mult": 1.5, "dist": 7.5, "range": 18.0},
			}
	return {}


func _color_of(c: String) -> Color:
	return COLOR_RED if c == "red" else COLOR_BLUE


func _in_attack_range(def: Dictionary, dist: float) -> bool:
	return not def.is_empty() and dist <= float(def.get("range", 10.0))


# ================================================================ 主循环

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_time += delta
	_flash = maxf(_flash - delta, 0.0)
	_update_visual()
	_update_anim(delta)

	var player = get_tree().get_first_node_in_group("player")
	var move_vel := Vector3.ZERO

	if player != null and player.alive:
		var to_player: Vector3 = player.global_position - global_position
		to_player.y = 0.0
		var dist := to_player.length()
		var dir := to_player / maxf(dist, 0.001)

		# 3D 模型朝向：追击时面向玩家，冲撞 / 跃击期间面向出招方向
		var atk_type: String = String(_attack_def.get("type", ""))
		if state == State.STRIKE and (atk_type == "lunge" or atk_type == "leap") and _strike_dir.length() > 0.05:
			_facing = _strike_dir
		else:
			_facing = dir

		match state:
			State.CHASE:
				_attack_cd -= delta
				if _attack_cd <= 0.0:
					_try_start_attack(player, dir, dist)
				if state == State.CHASE:
					move_vel = _chase_velocity(dir, dist, delta)
			State.WINDUP:
				_state_t -= delta
				if _state_t <= 0.0:
					_enter_strike(player)
			State.STRIKE:
				_state_t -= delta
				move_vel = _strike_velocity(delta, player)
				if _state_t <= 0.0:
					_end_strike(player)
			State.RECOVER:
				_state_t -= delta
				if _state_t <= 0.0:
					state = State.CHASE
					attack_color = ""
					_attack_cd = randf_range(1.1, 1.9) * (0.7 if is_boss else 1.0)

		# 敌人互相推开，避免全部叠在一个点上（冲撞 / 跃击过程中不参与）
		if state != State.STRIKE:
			for other in get_tree().get_nodes_in_group("enemies"):
				if other == self:
					continue
				var d: Vector3 = global_position - other.global_position
				d.y = 0.0
				var dd := d.length()
				if dd > 0.01 and dd < radius + other.radius:
					move_vel += d.normalized() * (radius + other.radius - dd) * 8.0

	_knock = _knock.move_toward(Vector3.ZERO, 35.0 * delta)
	velocity = move_vel + _knock
	velocity.y = 0.0
	move_and_slide()
	_update_facing(delta)


func _chase_velocity(dir: Vector3, dist: float, _delta: float) -> Vector3:
	match kind:
		Kind.BAT:
			# 蝙蝠：蛇皮走位，路线飘忽
			return dir.rotated(Vector3.UP, sin(_time * 7.0 + _wobble_seed) * 0.7) * speed
		Kind.MAGE:
			# 法师：离太远就靠近，太近就后撤，中间距离绕圈
			if dist > 7.5:
				return dir * speed
			elif dist < 4.75:
				return -dir * speed
			else:
				return dir.rotated(Vector3.UP, PI * 0.5) * (speed * 0.6)
		_:
			# 史莱姆 / 蝙蝠外近战 / Boss：直线追击
			return dir * speed


# ================================================================ 蓄力 → 出招

func _try_start_attack(player, dir: Vector3, dist: float) -> void:
	var table := _attack_table()
	if table.is_empty():
		return
	# 蓝 / 红交替出手（第一次随机），保证两种光都会出现
	var wanted := _next_color
	var other_color := "red" if wanted == "blue" else "blue"
	var chosen_def: Dictionary = table.get(wanted, {})
	var chosen_color := wanted
	if not _in_attack_range(chosen_def, dist):
		chosen_color = other_color
		chosen_def = table.get(other_color, {})
		if not _in_attack_range(chosen_def, dist):
			_attack_cd = 0.25
			return
	_next_color = other_color

	attack_color = chosen_color
	attack_name = chosen_def["name"]
	_attack_def = chosen_def
	_strike_dir = dir
	_struck = false
	state = State.WINDUP
	_state_t = float(chosen_def["windup"])

	var c := _color_of(chosen_color)
	match chosen_def["type"]:
		"leap":
			# 落点锁定在蓄力开始时的玩家位置，并在地面显示落点圈（提醒玩家走开 / 闪避）
			_target_pos = Vector3(player.global_position.x, 0.0, player.global_position.z)
			Fx.ring_burst(self, _target_pos, float(chosen_def["radius"]), c, float(chosen_def["windup"]) + float(chosen_def["strike"]), 0.35)
		"lunge":
			_target_pos = global_position + dir * float(chosen_def["dist"])
		_:
			_target_pos = player.global_position
	# 自身脚下的蓄力提示圈
	Fx.ring_burst(self, Vector3(global_position.x, 0.05, global_position.z), radius * 2.6, c, float(chosen_def["windup"]), 0.15)


func _enter_strike(player) -> void:
	state = State.STRIKE
	_state_t = float(_attack_def["strike"])
	strikes_done += 1
	_struck = false
	var t: String = _attack_def["type"]
	if t == "melee":
		_strike_dir = player.global_position - global_position
		_strike_dir.y = 0.0
		if _strike_dir.length() < 0.05:
			_strike_dir = Vector3.RIGHT
		_strike_dir = _strike_dir.normalized()
		_do_melee(player)
	elif t == "shoot":
		_do_shoot()
	elif t == "lunge":
		_target_pos = global_position + _strike_dir * float(_attack_def["dist"])
		Fx.slash_fx(self, global_position + _strike_dir * 1.0, _color_of(attack_color), 1.2, 0.25)
	elif t == "leap":
		pass


func _do_melee(player) -> void:
	var reach: float = float(_attack_def["reach"])
	var arc: float = float(_attack_def["arc"])
	var to_p: Vector3 = player.global_position - global_position
	to_p.y = 0.0
	var d := to_p.length()
	var hit: bool = d <= reach and (d < 0.05 or _strike_dir.dot(to_p.normalized()) >= cos(arc))
	Fx.slash_fx(self, global_position + _strike_dir * 1.3, _color_of(attack_color), reach / 1.6, 0.26)
	Fx.shake(self, 0.1)
	if hit:
		_damage_player(player, contact_damage * float(_attack_def["dmg_mult"]))


func _do_shoot() -> void:
	var count: int = int(_attack_def["count"])
	var spread: float = float(_attack_def["spread"])
	for i in count:
		var ang := (float(i) - float(count - 1) * 0.5) * spread
		_spawn_projectile(_strike_dir.rotated(Vector3.UP, ang))


func _strike_velocity(delta: float, player) -> Vector3:
	var t: String = _attack_def["type"]
	if t == "lunge":
		var total: float = maxf(float(_attack_def["strike"]), 0.05)
		var vel: Vector3 = _strike_dir * (float(_attack_def["dist"]) / total)
		# 冲撞过程碰到玩家就造成伤害（只结算一次）
		if not _struck and player != null and player.alive:
			var dx: float = player.global_position.x - global_position.x
			var dz: float = player.global_position.z - global_position.z
			if Vector2(dx, dz).length() < float(_attack_def["radius"]) + 0.45:
				_struck = true
				_damage_player(player, contact_damage * float(_attack_def["dmg_mult"]))
		return vel
	elif t == "leap":
		# 朝锁定落点移动，越接近落点越快
		var to_target: Vector3 = _target_pos - global_position
		to_target.y = 0.0
		if to_target.length() <= speed * delta * 4.0:
			return Vector3.ZERO
		return to_target / maxf(_state_t, 0.03)
	return Vector3.ZERO


func _end_strike(player) -> void:
	if _attack_def.get("type", "") == "leap":
		var r: float = float(_attack_def["radius"])
		Fx.ring_burst(self, Vector3(global_position.x, 0.05, global_position.z), r, _color_of(attack_color), 0.35, 0.25)
		Fx.shake(self, 0.16 if is_boss else 0.08)
		if player != null and player.alive:
			var dx: float = player.global_position.x - global_position.x
			var dz: float = player.global_position.z - global_position.z
			if Vector2(dx, dz).length() <= r + 0.3:
				_damage_player(player, contact_damage * float(_attack_def["dmg_mult"]))
	state = State.RECOVER
	_state_t = float(_attack_def["recover"])


func _damage_player(player, dmg: float) -> void:
	if player == null or not player.alive:
		return
	# 把本次攻击的闪光颜色告诉玩家：蓝光可被防御挡下并触发防反，红光只能闪避
	player.take_damage(dmg, attack_color)


func _update_visual() -> void:
	# c 表示当前状态的颜色（白 = 正常，闪白 / 红蓝脉冲 / 后摇灰），最后乘上主题染色 tint
	var c := Color.WHITE
	if _flash > 0.0:
		c = Color(3.0, 3.0, 3.0)
	elif state == State.WINDUP:
		var cc := _color_of(attack_color)
		var pulse: float = 0.55 + 0.45 * absf(sin(_time * 18.0))
		c = Color(cc.r * 2.4 * pulse + 0.15, cc.g * 2.4 * pulse + 0.15, cc.b * 2.4 * pulse + 0.15)
	elif state == State.STRIKE:
		var c2 := _color_of(attack_color)
		c = Color(c2.r * 1.7 + 0.2, c2.g * 1.7 + 0.2, c2.b * 1.7 + 0.2)
	elif state == State.RECOVER:
		c = Color(0.8, 0.8, 0.86)
	if using_model:
		# 3D 模型：把主题染色 × 状态色传给统一 shader；分量 > 1 时叠加自发光（闪白 / 蓄力脉冲）
		var st := Color(tint.r * c.r, tint.g * c.g, tint.b * c.b, 1.0)
		var glow: float = clampf(maxf(maxf(c.r, c.g), c.b) - 1.0, 0.0, 2.5) * 0.9
		if model_inst is MonsterArt:
			# 逐层建模的怪物已自带主题配色，这里只叠一层淡主题染色，状态色直接乘状态 c（不再二次乘 tint）
			var soft_tint: Color = Color.WHITE.lerp(tint, 0.38)
			var st2 := Color(c.r, c.g, c.b, 1.0)
			for m in model_mats:
				m.set_shader_parameter("tint", soft_tint)
				m.set_shader_parameter("state_color", st2)
				m.set_shader_parameter("glow", glow)
		else:
			for m in model_mats:
				m.set_shader_parameter("tint", tint)
				m.set_shader_parameter("state_color", st)
				m.set_shader_parameter("glow", glow)
	else:
		sprite.modulate = Color(tint.r * c.r, tint.g * c.g, tint.b * c.b, sprite.modulate.a)


func _spawn_projectile(dir: Vector3) -> void:
	if projectile_parent == null:
		return
	var p = PROJECTILE_SCENE.instantiate()
	p.position = global_position + dir * (radius + 0.3)
	p.position.y = 0.85
	p.direction = dir
	p.speed = 6.5
	var base_dmg: float = projectile_damage if projectile_damage > 0.0 else contact_damage * 0.8
	p.damage = base_dmg * float(_attack_def.get("dmg_mult", 1.0))
	p.color_type = attack_color
	projectile_parent.add_child(p)


# ================================================================ 受伤 / 死亡

## 受到伤害（由攻击判定调用），返回实际造成的伤害值
func take_damage(amount: float, knock_dir: Vector3 = Vector3.ZERO, knock_power: float = 0.0) -> float:
	if _dead:
		return 0.0
	hp -= amount
	_flash = 0.1
	_hurt_t = 0.22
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
	if using_model:
		# 3D 模型：播放死亡动作 + 压扁，稍后移除
		_play_anim_direct("death", 0.05)
		tw.set_parallel(true)
		tw.tween_property(self, "scale", Vector3(1.2, 0.16, 1.2), 0.3)
		tw.chain().tween_interval(0.12)
		tw.chain().tween_callback(queue_free)
	else:
		tw.set_parallel(true)
		tw.tween_property(self, "scale", Vector3(1.4, 0.12, 1.4), 0.12)
		tw.tween_property(sprite, "modulate:a", 0.0, 0.18)
		tw.chain().tween_callback(queue_free)