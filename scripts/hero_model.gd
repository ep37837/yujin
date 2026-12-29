class_name HeroModel
extends Node3D
## 3D 主角 / 黑甲 BOSS 模型：
## Quaternius 成年男性素体（assets/models/hero2/male.glb）+ 手绘分区着色（hero_model.gdshader）
## + 程序化配件（金色短发 / 猩红破围巾 / 风衣下摆 / 长剑；BOSS 版：角盔 / 肩甲 / 披风 / 巨剑）。
## 动画来自同目录 anim1.glb / anim2.glb，自动重定向到 Armature/Skeleton3D:<骨骼名>。

const MODEL_PATH := "res://assets/models/hero2/male.glb"
const ANIM_FILES := ["res://assets/models/hero2/anim1.glb", "res://assets/models/hero2/anim2.glb"]
const HERO_SHADER := preload("res://assets/shaders/hero_model.gdshader")
const MODEL_HEIGHT := 1.96          # 素体站立高度（米）
const LOOP_ANIMS := ["Idle", "Jog_Fwd", "Walk", "Sword_Idle", "Crouch_Idle", "Spell_Simple_Idle", "Idle_FoldArms", "NinjaJump_Idle"]

# ---------- 对外可读参数 ----------
var armor_mode: bool = false
var full_helm: bool = false
var model_scale: float = 1.0
var body: Node3D = null
var skeleton: Skeleton3D = null
var ap: AnimationPlayer = null
var mats: Array[ShaderMaterial] = []       # 跟随状态色变化的材质（身体 + 配件）
var emissive_mats: Array[ShaderMaterial] = []   # 自发光材质（红眼 / 剑铭文等，不跟状态色）

var _base_anim: String = "Idle"
var _cur_anim: String = ""
var _lock_t: float = 0.0
var _dead: bool = false
var _time: float = 0.0
var _scarf_mesh: ArrayMesh = null
var _scarf_node: Node3D = null
var _scarf_segs: int = 7
var _scarf_len: float = 1.05
var _scarf_w0: float = 0.20
var _scarf_w1: float = 0.11
var _scarf_droop: float = 0.30
var _cape_mesh: ArrayMesh = null
var _cape_node: Node3D = null
var _cape_segs: int = 7
var _cape_len: float = 1.35
var _cape_w0: float = 0.62
var _cape_w1: float = 0.98
var _cape_droop: float = 0.20

static var _lib_cache: AnimationLibrary = null
static var _scene_cache: PackedScene = null


## opts: { "armor_mode": bool, "full_helm": bool, "height": float(目标身高，米) }
func build(opts: Dictionary = {}) -> void:
	armor_mode = bool(opts.get("armor_mode", false))
	full_helm = bool(opts.get("full_helm", armor_mode))
	var target_h: float = float(opts.get("height", 2.30))
	model_scale = target_h / MODEL_HEIGHT
	scale = Vector3.ONE * model_scale
	_build_body()
	_build_animations()
	if armor_mode:
		_build_boss_gear()
	else:
		_build_hero_gear()
	play_base("Idle")
	set_state("normal")


# ================================================================ 素体与材质

func _build_body() -> void:
	if _scene_cache == null:
		_scene_cache = load(MODEL_PATH) as PackedScene
	var inst: Node3D = _scene_cache.instantiate() as Node3D
	inst.name = "Body"
	body = inst
	add_child(inst)
	skeleton = _find_skeleton(inst)
	# 主网格套手绘分区着色
	var hero_sm: ShaderMaterial = null
	for mi in _mesh_list(inst):
		if mi.mesh == null:
			continue
		var nm := String(mi.name)
		if nm == "Eyes" or nm == "Eyebrows":
			var col := Color(0.94, 0.95, 0.92) if nm == "Eyes" else Color(0.14, 0.10, 0.08)
			var sm := ModelStyle.make_toon(null, col, Color.WHITE, {"ink": 0.78, "ink_width": 2.0})
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, sm)
			mats.append(sm)
			continue
		var src_tex: Texture2D = null
		for s in mi.mesh.get_surface_count():
			var src: Material = mi.get_active_material(s)
			if src is BaseMaterial3D:
				var bm := src as BaseMaterial3D
				if bm.albedo_texture != null:
					src_tex = bm.albedo_texture
				mi.set_surface_override_material(s, null)
		if hero_sm == null:
			hero_sm = ShaderMaterial.new()
			hero_sm.shader = HERO_SHADER
			hero_sm.set_shader_parameter("base_color", Color.WHITE)
			hero_sm.set_shader_parameter("tint", Color.WHITE)
			hero_sm.set_shader_parameter("state_color", Color.WHITE)
			hero_sm.set_shader_parameter("use_texture", src_tex != null)
			if src_tex != null:
				hero_sm.set_shader_parameter("albedo_tex", src_tex)
			# 注意：Godot 4.8 的 vertex() 里 VERTEX 已经带蒙皮后的骨架空间坐标（脚底 y=0，头顶 y≈1.96）
			hero_sm.set_shader_parameter("skin_top", 1.52)
			hero_sm.set_shader_parameter("hand_x", 0.50)
			hero_sm.set_shader_parameter("boot_y", 0.22)
			hero_sm.set_shader_parameter("armor_mode", armor_mode)
			hero_sm.set_shader_parameter("full_helm", full_helm)
			if armor_mode:
				hero_sm.set_shader_parameter("coat_color", Color(0.30, 0.32, 0.40))
				hero_sm.set_shader_parameter("coat_hi", Color(0.46, 0.49, 0.60))
				hero_sm.set_shader_parameter("boot_color", Color(0.16, 0.17, 0.22))
				hero_sm.set_shader_parameter("accent_color", Color(0.95, 0.18, 0.14))
				hero_sm.set_shader_parameter("skin_color", Color(0.80, 0.72, 0.68))
				hero_sm.set_shader_parameter("ink", 0.86)
				hero_sm.set_shader_parameter("shade_floor", 0.52)
			else:
				hero_sm.set_shader_parameter("coat_color", Color(0.10, 0.115, 0.17))
				hero_sm.set_shader_parameter("coat_hi", Color(0.19, 0.21, 0.30))
				hero_sm.set_shader_parameter("boot_color", Color(0.17, 0.105, 0.075))
				hero_sm.set_shader_parameter("accent_color", Color(0.86, 0.20, 0.16))
				hero_sm.set_shader_parameter("skin_color", Color(1.0, 0.90, 0.82))
				hero_sm.set_shader_parameter("ink", 0.78)
				hero_sm.set_shader_parameter("shade_floor", 0.60)
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, hero_sm)
		if not mats.has(hero_sm):
			mats.append(hero_sm)


func _build_animations() -> void:
	if _lib_cache == null:
		_lib_cache = _load_anim_library()
	ap = AnimationPlayer.new()
	ap.name = "Anim"
	add_child(ap)
	ap.root_node = ap.get_path_to(self)
	ap.add_animation_library("", _lib_cache)


static func _load_anim_library() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for af in ANIM_FILES:
		if not ResourceLoader.exists(af):
			continue
		var src: Node = (load(af) as PackedScene).instantiate()
		var sap := _find_anim_player(src)
		if sap != null:
			for an in sap.get_animation_list():
				var aname := String(an)
				if lib.has_animation(aname):
					continue
				var a: Animation = sap.get_animation(an).duplicate(true)
				a.loop_mode = Animation.LOOP_LINEAR if aname in LOOP_ANIMS else Animation.LOOP_NONE
				for ti in a.get_track_count():
					var tp: String = str(a.track_get_path(ti))
					var bone: String = tp.get_slice(":", 1)
					if bone != "":
						bone = bone.get_file()
						a.track_set_path(ti, NodePath("Body/Armature/Skeleton3D:" + bone))
				lib.add_animation(aname, a)
		src.free()
	return lib


# ================================================================ 主角配件

func _build_hero_gear() -> void:
	var hair := Color(0.94, 0.70, 0.26)
	var hair_hi := Color(1.0, 0.82, 0.40)
	var crimson := Color(0.74, 0.13, 0.12)
	var crimson_dk := Color(0.52, 0.09, 0.09)
	var coat := Color(0.115, 0.135, 0.21)
	var coat_trim := Color(0.62, 0.50, 0.30)

	# ----- 金色短发（挂 Head 骨，注意留出正面脸部）-----
	var head := _bone_attach("Head", "HeadGear")
	if head != null:
		_sphere(head, Vector3(0.0, 0.245, -0.030), Vector3(0.170, 0.132, 0.182), hair)
		_sphere(head, Vector3(0.0, 0.175, -0.085), Vector3(0.166, 0.145, 0.140), hair)
		# 额前碎刘海（向右前方扫，只盖住发际线）
		_sphere(head, Vector3(-0.075, 0.322, 0.078), Vector3(0.058, 0.070, 0.055), hair_hi, Vector3(-24.0, 0.0, 20.0))
		_sphere(head, Vector3(-0.012, 0.332, 0.092), Vector3(0.055, 0.078, 0.052), hair, Vector3(-30.0, 0.0, 6.0))
		_sphere(head, Vector3(0.052, 0.326, 0.082), Vector3(0.052, 0.068, 0.052), hair_hi, Vector3(-26.0, 0.0, -16.0))
		_sphere(head, Vector3(0.112, 0.292, 0.042), Vector3(0.048, 0.075, 0.058), hair, Vector3(-14.0, 0.0, -28.0))
		# 头顶翘起的碎发束
		_sphere(head, Vector3(-0.048, 0.378, 0.010), Vector3(0.056, 0.082, 0.058), hair_hi, Vector3(-10.0, 0.0, 22.0))
		_sphere(head, Vector3(0.046, 0.372, -0.025), Vector3(0.052, 0.078, 0.056), hair, Vector3(8.0, 0.0, -18.0))
		_sphere(head, Vector3(0.0, 0.362, -0.088), Vector3(0.062, 0.084, 0.058), hair, Vector3(26.0, 0.0, 0.0))
		# 鬓角
		_sphere(head, Vector3(-0.150, 0.170, 0.018), Vector3(0.034, 0.082, 0.058), hair)
		_sphere(head, Vector3(0.150, 0.170, 0.018), Vector3(0.034, 0.082, 0.058), hair)
		# 围到嘴边的破围巾（挂在头部，只遮下巴和嘴，露出眼睛）
		var wrap := _torus(head, Vector3(0.0, 0.058, 0.014), Vector3(1.0, 1.18, 1.06), crimson, 0.108, 0.190)
		if wrap != null:
			wrap.name = "ScarfWrap"
		# 围巾在脸侧打的结
		_sphere(head, Vector3(-0.150, 0.085, -0.030), Vector3(0.056, 0.062, 0.056), crimson_dk)

	# ----- 围巾绕颈 + 身后飘带（挂 spine_03 骨，跟随上身动画）-----
	var chest := _bone_attach("spine_03", "ScarfChest")
	if chest != null:
		_torus(chest, Vector3(0.0, 0.215, 0.004), Vector3(1.22, 1.35, 1.22), crimson_dk, 0.100, 0.190)
		_scarf_node = Node3D.new()
		_scarf_node.name = "ScarfTail"
		_scarf_node.position = Vector3(0.06, 0.20, -0.14)
		chest.add_child(_scarf_node)
		_scarf_mesh = ArrayMesh.new()
		var smi := MeshInstance3D.new()
		smi.name = "ScarfMesh"
		smi.mesh = _scarf_mesh
		smi.material_override = _make_mat(crimson, {"ink": 0.72, "shade_floor": 0.62})
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_scarf_node.add_child(smi)
		_rebuild_ribbon(_scarf_mesh, _scarf_segs, _scarf_len, _scarf_w0, _scarf_w1, _scarf_droop, 0.0)

	# ----- 风衣下摆（挂 pelvis 骨）-----
	var pelvis := _bone_attach("pelvis", "CoatTail")
	if pelvis != null:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.20
		cyl.bottom_radius = 0.34
		cyl.height = 0.54
		cyl.radial_segments = 12
		cyl.rings = 2
		cyl.cap_top = false
		cyl.cap_bottom = false
		var cmi := MeshInstance3D.new()
		cmi.name = "CoatSkirt"
		cmi.mesh = cyl
		cmi.material_override = _make_mat(coat, {"ink": 0.8, "shade_floor": 0.64})
		cmi.position = Vector3(0.0, -0.26, 0.005)
		cmi.scale = Vector3(1.0, 1.0, 0.80)
		pelvis.add_child(cmi)
		# 下摆一圈暗金滚边
		_torus(pelvis, Vector3(0.0, -0.525, 0.004), Vector3(1.0, 0.30, 0.80), coat_trim, 0.30, 0.345)
		# 腰带 + 金扣
		var belt := _torus(pelvis, Vector3(0.0, -0.06, 0.0), Vector3(1.0, 0.9, 0.80), Color(0.24, 0.16, 0.10), 0.175, 0.225)
		if belt != null:
			belt.name = "Belt"
		_sphere(pelvis, Vector3(0.0, -0.055, 0.185), Vector3(0.050, 0.048, 0.022), Color(0.86, 0.68, 0.30))
		# 风衣后摆开衩，向两侧略微展开
		_sphere(pelvis, Vector3(-0.185, -0.42, -0.135), Vector3(0.115, 0.21, 0.050), coat, Vector3(18.0, 12.0, -12.0))
		_sphere(pelvis, Vector3(0.185, -0.42, -0.135), Vector3(0.115, 0.21, 0.050), coat, Vector3(18.0, -12.0, 12.0))

	# ----- 祖传长剑（挂 hand_r 骨）-----
	var hand := _bone_attach("hand_r", "SwordHand")
	if hand != null:
		_build_sword(hand, false)


# ================================================================ BOSS 配件（堕落骑士）

func _build_boss_gear() -> void:
	var steel := Color(0.24, 0.26, 0.34)
	var steel_hi := Color(0.38, 0.41, 0.52)
	var steel_dk := Color(0.13, 0.14, 0.19)
	var crimson := Color(0.48, 0.055, 0.075)
	var crimson_dk := Color(0.30, 0.035, 0.055)
	var red_glow := Color(1.0, 0.20, 0.12)

	# ----- 角盔（挂 Head 骨）-----
	var head := _bone_attach("Head", "HelmGear")
	if head != null:
		# 盔顶 + 后脑
		_sphere(head, Vector3(0.0, 0.265, -0.030), Vector3(0.188, 0.150, 0.192), steel)
		_sphere(head, Vector3(0.0, 0.185, -0.070), Vector3(0.178, 0.155, 0.155), steel_dk)
		# 护额 / 面甲桥 / 护颊
		_box(head, Vector3(0.0, 0.262, 0.135), Vector3(0.265, 0.130, 0.055), steel_hi, Vector3(-16.0, 0.0, 0.0))
		_box(head, Vector3(0.0, 0.175, 0.168), Vector3(0.060, 0.190, 0.050), steel_hi, Vector3(-4.0, 0.0, 0.0))
		_box(head, Vector3(-0.128, 0.128, 0.082), Vector3(0.055, 0.170, 0.125), steel, Vector3(0.0, 16.0, 0.0))
		_box(head, Vector3(0.128, 0.128, 0.082), Vector3(0.055, 0.170, 0.125), steel, Vector3(0.0, -16.0, 0.0))
		# 头盔红缨脊冠
		_box(head, Vector3(0.0, 0.385, -0.030), Vector3(0.036, 0.115, 0.300), crimson_dk, Vector3(12.0, 0.0, 0.0))
		# 左右弯角（两段：根部从盔侧长出斜上，尖端外弯）
		for sx in [-1.0, 1.0]:
			var horn1 := _cone(head, Vector3(sx * 0.265, 0.362, -0.010), 0.064, 0.34, steel_hi, Vector3(0.0, 0.0, -sx * 50.0))
			if horn1 != null:
				horn1.name = "Horn"
			_cone(head, Vector3(sx * 0.470, 0.478, 0.008), 0.044, 0.28, steel_hi, Vector3(0.0, 0.0, -sx * 84.0))
		# 发光的红眼
		for sx in [-1.0, 1.0]:
			var eye := _sphere_emissive(head, Vector3(sx * 0.058, 0.198, 0.168), Vector3(0.026, 0.016, 0.020), red_glow, 2.6)
			if eye != null:
				eye.name = "RedEye"

	# ----- 肩甲 / 胸甲徽记 / 披风（挂 spine_03）-----
	var chest := _bone_attach("spine_03", "ArmorChest")
	if chest != null:
		for sx in [-1.0, 1.0]:
			var pad := _sphere(chest, Vector3(sx * 0.292, 0.165, 0.0), Vector3(0.165, 0.115, 0.175), steel)
			if pad != null:
				pad.name = "Pauldron"
			_sphere(chest, Vector3(sx * 0.315, 0.235, 0.0), Vector3(0.105, 0.070, 0.125), steel_hi)
			_cone(chest, Vector3(sx * 0.385, 0.275, 0.0), 0.042, 0.22, steel_hi, Vector3(0.0, 0.0, sx * 55.0))
		# 胸甲片 + 暗红菱形徽记
		_box(chest, Vector3(0.0, 0.115, 0.118), Vector3(0.33, 0.27, 0.055), steel, Vector3(4.0, 0.0, 0.0))
		_sphere_emissive(chest, Vector3(0.0, 0.125, 0.158), Vector3(0.034, 0.050, 0.018), red_glow, 1.4)
		# 腰带
		_torus(chest, Vector3(0.0, -0.035, 0.0), Vector3(1.0, 0.9, 0.82), steel_dk, 0.185, 0.235)
		# 背后的暗红残破披风
		_cape_node = Node3D.new()
		_cape_node.name = "Cape"
		_cape_node.position = Vector3(0.0, 0.20, -0.135)
		chest.add_child(_cape_node)
		_cape_mesh = ArrayMesh.new()
		var cmi := MeshInstance3D.new()
		cmi.name = "CapeMesh"
		cmi.mesh = _cape_mesh
		cmi.material_override = _make_mat(crimson, {"ink": 0.74, "shade_floor": 0.58})
		_cape_node.add_child(cmi)
		_rebuild_cape(0.0)
		# 肩后披风扣
		_sphere(chest, Vector3(-0.20, 0.235, -0.10), Vector3(0.045, 0.045, 0.030), steel_hi)
		_sphere(chest, Vector3(0.20, 0.235, -0.10), Vector3(0.045, 0.045, 0.030), steel_hi)

	# 腿甲（挂 pelvis）：护膝 + 胫甲
	var pelvis := _bone_attach("pelvis", "ArmorLegs")
	if pelvis != null:
		for sx in [-1.0, 1.0]:
			_sphere(pelvis, Vector3(sx * 0.115, -0.44, 0.075), Vector3(0.085, 0.105, 0.085), steel_hi)
		# 腰间战裙
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.225
		cyl.bottom_radius = 0.375
		cyl.height = 0.52
		cyl.radial_segments = 12
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var cmi2 := MeshInstance3D.new()
		cmi2.name = "TassetSkirt"
		cmi2.mesh = cyl
		cmi2.material_override = _make_mat(crimson_dk, {"ink": 0.78, "shade_floor": 0.6})
		cmi2.position = Vector3(0.0, -0.26, 0.0)
		cmi2.scale = Vector3(1.0, 1.0, 0.85)
		pelvis.add_child(cmi2)

	# ----- 巨剑（挂 hand_r）-----
	var hand := _bone_attach("hand_r", "GreatSwordHand")
	if hand != null:
		_build_sword(hand, true)


# ================================================================ 剑

func _build_sword(hand: BoneAttachment3D, great: bool) -> void:
	var steel := Color(0.74, 0.79, 0.88)
	var steel_dk := Color(0.42, 0.46, 0.58)
	var dark := Color(0.20, 0.22, 0.30)
	var gold := Color(0.80, 0.62, 0.28)
	var grip_col := Color(0.24, 0.15, 0.10)
	var red := Color(1.0, 0.22, 0.14)
	var root := Node3D.new()
	root.name = "GreatSword" if great else "Sword"
	root.position = Vector3(0.0, 0.085, 0.0)
	root.rotation_degrees = Vector3(0.0, 0.0, -90.0)   # 剑身沿手骨 +X（静止姿态里朝上）
	hand.add_child(root)
	var k: float = 1.55 if great else 1.0
	var bw: float = 0.17 if great else 0.088
	var bl: float = 1.42 if great else 1.02
	var th: float = 0.040 if great else 0.026
	# 剑身
	var blade_col: Color = steel_dk if great else steel
	_box(root, Vector3(0.0, 0.16 + bl * 0.5, 0.0), Vector3(bw, bl, th), blade_col)
	# 剑刃中脊 / 铭文槽
	if great:
		var rune := _box_emissive(root, Vector3(0.0, 0.16 + bl * 0.5, 0.0), Vector3(bw * 0.22, bl * 0.82, th + 0.008), red, 2.2)
		if rune != null:
			rune.name = "Rune"
	else:
		_box(root, Vector3(0.0, 0.16 + bl * 0.5, 0.0), Vector3(bw * 0.2, bl * 0.86, th + 0.006), Color(0.90, 0.93, 0.98))
	# 剑尖
	_cone(root, Vector3(0.0, 0.16 + bl + 0.09, 0.0), bw * 0.48, 0.20, blade_col)
	# 护手
	_box(root, Vector3(0.0, 0.13, 0.0), Vector3((0.40 if great else 0.28) * k, 0.062 * k, 0.075 * k), gold if not great else dark)
	if great:
		for sx in [-1.0, 1.0]:
			_cone(root, Vector3(sx * 0.19, 0.19, 0.0), 0.036, 0.14, dark, Vector3(0.0, 0.0, sx * -28.0))
	# 握柄
	var grip := CylinderMesh.new()
	grip.top_radius = 0.028 * k
	grip.bottom_radius = 0.030 * k
	grip.height = 0.24 * k
	grip.radial_segments = 8
	var gi := MeshInstance3D.new()
	gi.mesh = grip
	gi.material_override = _make_mat(grip_col, {"ink": 0.78})
	gi.position = Vector3(0.0, -0.02 - 0.12 * k + 0.10, 0.0)
	root.add_child(gi)
	# 剑首
	_sphere(root, Vector3(0.0, 0.16 - 0.24 * k - 0.01 * k, 0.0), Vector3(0.046, 0.046, 0.046) * k, gold if not great else dark)


# ================================================================ 飘带 / 披风网格

func _rebuild_ribbon(mesh: ArrayMesh, segs: int, length: float, w0: float, w1: float, droop: float, t: float) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in segs + 1:
		var f: float = float(i) / float(segs)
		var z: float = -length * f
		var y: float = -droop * pow(f, 1.6) + sin(t * 5.0 - f * 4.2) * 0.055 * f + sin(t * 2.3 - f * 2.0) * 0.03 * f
		var x: float = sin(t * 3.1 - f * 3.0) * 0.085 * f
		var w: float = lerpf(w0, w1, f) * (1.0 - 0.35 * f * f * f)
		verts.append(Vector3(x - w * 0.5, y, z))
		verts.append(Vector3(x + w * 0.5, y + 0.012 * sin(i * 2.1), z))
		normals.append(Vector3(0.0, 0.9, -0.4).normalized())
		normals.append(Vector3(0.0, 0.9, -0.4).normalized())
	if segs > 0:
		for i in segs:
			var a: int = i * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	_apply_mesh(mesh, verts, normals, idx)


func _rebuild_ribbon_cloth(mesh: ArrayMesh, segs: int, length: float, w0: float, w1: float, droop: float, t: float) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in segs + 1:
		var f: float = float(i) / float(segs)
		var z: float = -length * f
		var y: float = -droop * pow(f, 1.7) + sin(t * 3.4 - f * 3.6) * 0.075 * f
		var xc: float = sin(t * 2.2 - f * 2.4) * 0.10 * f
		var w: float = lerpf(w0, w1, f)
		for s in [-1.0, 1.0]:
			var x: float = xc + s * w * 0.5
			verts.append(Vector3(x, y, z + 0.05 * sin(f * 5.0 + t * 1.5) * f))
			normals.append(Vector3(0.0, 0.7, -0.7).normalized())
	if segs > 0:
		for i in segs:
			var a: int = i * 2
			var sub := i
			# 下摆做成锯齿破边：每两列下沿长短交替
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	# 让下摆参差不齐：最后一个顶点对往下多拉一点
	if verts.size() >= 4:
		verts[verts.size() - 2].y -= 0.16
		verts[verts.size() - 1].y -= 0.06
	_apply_mesh(mesh, verts, normals, idx)


func _apply_mesh(mesh: ArrayMesh, verts: PackedVector3Array, normals: PackedVector3Array, idx: PackedInt32Array) -> void:
	mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _rebuild_cape(t: float) -> void:
	if _cape_mesh != null:
		_rebuild_ribbon_cloth(_cape_mesh, _cape_segs, _cape_len, _cape_w0, _cape_w1, _cape_droop, t)


# ================================================================ 动画

func play_base(anim: String, blend: float = 0.18) -> void:
	_base_anim = anim
	if _dead or ap == null or not ap.has_animation(anim):
		return
	if _cur_anim == anim and ap.is_playing():
		return
	_cur_anim = anim
	ap.play(anim, blend)


func set_locomotion(moving: bool) -> void:
	if _dead or _lock_t > 0.0:
		return
	play_base("Jog_Fwd" if moving else "Idle")


## 一次性动作（攻击 / 特攻 / 受击 / 翻滚），duration 秒后自动回到基础动作
func play_oneshot(anim: String, duration: float, speed: float = 1.0, blend: float = 0.08) -> void:
	if _dead or ap == null or not ap.has_animation(anim):
		return
	_cur_anim = anim
	ap.play(anim, blend, speed)
	_lock_t = maxf(duration, 0.05)


func play_death() -> void:
	_dead = true
	if ap != null and ap.has_animation("Death01"):
		ap.play("Death01", 0.08)
		ap.seek(0.0, true)


func reset_visual() -> void:
	_dead = false
	_lock_t = 0.0
	_cur_anim = ""
	play_base("Idle", 0.0)
	set_state("normal")


func _process(delta: float) -> void:
	_time += delta
	if _lock_t > 0.0:
		_lock_t = maxf(_lock_t - delta, 0.0)
		if _lock_t <= 0.0 and not _dead:
			_cur_anim = ""
			play_base(_base_anim, 0.15)
	if _scarf_mesh != null:
		_rebuild_ribbon(_scarf_mesh, _scarf_segs, _scarf_len, _scarf_w0, _scarf_w1, _scarf_droop, _time)
	if _cape_mesh != null:
		# 披风摆动慢一点
		_rebuild_cape(_time * 0.62)


# ================================================================ 状态着色

## mode: normal / invuln / hurt / guard / counter
func set_state(mode: String) -> void:
	var st := Color.WHITE
	var glow := 0.0
	match mode:
		"invuln":
			st = Color(0.78, 0.98, 1.10, 1.0); glow = 0.30
		"hurt":
			st = Color(1.55, 0.55, 0.55, 1.0); glow = 0.65
		"guard":
			st = Color(0.55, 0.82, 1.12, 1.0); glow = 0.22
		"counter":
			st = Color(1.25, 1.08, 0.62, 1.0); glow = 0.30
	for m in mats:
		if m == null:
			continue
		m.set_shader_parameter("state_color", st)
		m.set_shader_parameter("glow", glow)


# ================================================================ 小工具

func _make_mat(col: Color, opts: Dictionary = {}) -> ShaderMaterial:
	var sm := ModelStyle.make_toon(null, col, Color.WHITE, opts)
	mats.append(sm)
	return sm


func _make_emissive_mat(col: Color, glow: float) -> ShaderMaterial:
	var sm := ModelStyle.make_toon(null, col, Color.WHITE, {"ink": 0.55})
	sm.set_shader_parameter("glow_color", col)
	sm.set_shader_parameter("glow", glow)
	emissive_mats.append(sm)
	return sm


func _bone_attach(bone: String, node_name: String) -> BoneAttachment3D:
	if skeleton == null:
		return null
	var bi: int = skeleton.find_bone(bone)
	if bi < 0:
		return null
	var ba := BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_idx = bi
	ba.bone_name = bone
	skeleton.add_child(ba)
	return ba


func _sphere(parent: Node3D, pos: Vector3, radii: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 7
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.scale = radii
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _make_mat(col, {"ink": 0.8, "shade_floor": 0.64})
	parent.add_child(mi)
	return mi


func _sphere_emissive(parent: Node3D, pos: Vector3, radii: Vector3, col: Color, glow: float) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 5
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.scale = radii
	mi.position = pos
	mi.material_override = _make_emissive_mat(col, glow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _make_mat(col, {"ink": 0.82, "shade_floor": 0.62})
	parent.add_child(mi)
	return mi


func _box_emissive(parent: Node3D, pos: Vector3, size: Vector3, col: Color, glow: float) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	mi.material_override = _make_emissive_mat(col, glow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _cone(parent: Node3D, pos: Vector3, radius: float, height: float, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _make_mat(col, {"ink": 0.82, "shade_floor": 0.62})
	parent.add_child(mi)
	return mi


func _torus(parent: Node3D, pos: Vector3, scl: Vector3, col: Color, inner: float, outer: float) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 16
	tm.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.position = pos
	mi.scale = scl
	mi.material_override = _make_mat(col, {"ink": 0.78, "shade_floor": 0.62})
	parent.add_child(mi)
	return mi


# ================================================================ 静态查找

static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null


static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null


func _mesh_list(node: Node, out: Array = []) -> Array:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_mesh_list(c, out)
	return out