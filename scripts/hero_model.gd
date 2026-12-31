class_name HeroModel
extends Node3D
## 3D 主角 / 黑甲 BOSS 模型：
## Quaternius 成年男性素体（assets/models/hero2/male.glb）+ 手绘分区着色（hero_model.gdshader）
## + 程序化配件（金色短发 / 猩红破围巾 / 风衣下摆 / 长剑；BOSS 版：角盔 / 肩甲 / 披风 / 巨剑）。
## 动画来自同目录 anim1.glb / anim2.glb，自动重定向到 Armature/Skeleton3D:<骨骼名>。

const MODEL_PATH := "res://assets/models/hero2/male.glb"
const V11_MODEL_PATH := "res://assets/models/hero_v11/yujin_hero_v11_z090d.glb"
const ANIM_FILES := ["res://assets/models/hero2/anim1.glb", "res://assets/models/hero2/anim2.glb"]
const HERO_SHADER := preload("res://assets/shaders/hero_model.gdshader")
const MODEL_HEIGHT := 1.96          # 旧素体站立高度（米）
const V11_MODEL_HEIGHT := 1.82      # z090d 导入后的实际站立高度（米）
const USE_V11_HERO := true          # 普通主角优先使用 v1.1 实验高模；BOSS 形态仍用旧骨架/甲胄流程
const LOOP_ANIMS := ["Idle", "Jog_Fwd", "Walk", "Sword_Idle", "Crouch_Idle", "Spell_Simple_Idle", "Idle_FoldArms", "NinjaJump_Idle"]

# ---------- 对外可读参数 ----------
var armor_mode: bool = false
var full_helm: bool = false
var use_v11: bool = false
var model_scale: float = 1.0
var body: Node3D = null
var _skeleton_anim_path: String = "Body/Armature/Skeleton3D"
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
var _scarf_segs: int = 10
var _scarf_len: float = 1.16
var _scarf_w0: float = 0.22
var _scarf_w1: float = 0.105
var _scarf_droop: float = 0.27
var _cape_mesh: ArrayMesh = null
var _cape_node: Node3D = null
var _cape_segs: int = 12
var _cape_len: float = 1.02
var _cape_w0: float = 0.62
var _cape_w1: float = 0.88
var _cape_droop: float = 0.70

static var _lib_caches: Dictionary = {}
static var _scene_cache: PackedScene = null


## opts: { "armor_mode": bool, "full_helm": bool, "height": float(目标身高，米) }
func build(opts: Dictionary = {}) -> void:
	armor_mode = bool(opts.get("armor_mode", false))
	full_helm = bool(opts.get("full_helm", armor_mode))
	use_v11 = not armor_mode and USE_V11_HERO and (
		ResourceLoader.exists(V11_MODEL_PATH) or FileAccess.file_exists(V11_MODEL_PATH)
	)
	var target_h: float = float(opts.get("height", 2.30))
	model_scale = target_h / (V11_MODEL_HEIGHT if use_v11 else MODEL_HEIGHT)
	scale = Vector3.ONE * model_scale
	_build_body()
	if body == null:
		push_error("HeroModel: 无法创建角色模型，已停止构建角色外观。")
		return
	_build_animations()
	if armor_mode:
		_build_boss_gear()
	else:
		_build_hero_gear()
	play_base("Idle")
	set_state("normal")


# ================================================================ 素体与材质

func _build_body() -> void:
	var inst: Node3D
	if use_v11:
		inst = _instantiate_v11_body()
	else:
		inst = _instantiate_legacy_body()
	if inst == null:
		return
	inst.name = "Body"
	body = inst
	add_child(inst)
	skeleton = _find_skeleton(inst)
	if skeleton != null:
		_skeleton_anim_path = str(get_path_to(skeleton))
	if use_v11:
		_style_v11_body(inst)
		return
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
	# 普通主角：旧素体网格整组隐藏（只保留骨架/动作），外观完全由 HeroArt 新模型负责
	if not armor_mode:
		for mi in _mesh_list(inst):
			mi.visible = false


## 正常导入时走 PackedScene；若本机编辑器尚未生成 .import，则直接解析 GLB 源文件兜底。
func _instantiate_v11_body() -> Node3D:
	if ResourceLoader.exists(V11_MODEL_PATH):
		var packed := load(V11_MODEL_PATH) as PackedScene
		if packed != null:
			var instance := packed.instantiate()
			if instance is Node3D:
				return instance as Node3D
			if instance != null:
				instance.free()
			push_warning("Hero v1.1 场景根节点不是 Node3D，尝试旧模型回退。")
		else:
			push_warning("Hero v1.1 PackedScene 加载失败，尝试直接解析 GLB。")
	var global_path := ProjectSettings.globalize_path(V11_MODEL_PATH)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(global_path, state)
	if err == OK:
		var generated := doc.generate_scene(state)
		if generated is Node3D:
			return generated as Node3D
		if generated != null:
			generated.free()
			push_warning("Hero v1.1 GLB 根节点不是 Node3D，尝试旧模型回退。")
	else:
		push_warning("Hero v1.1 GLB 解析失败：%s err=%d，尝试旧模型回退。" % [global_path, err])
	use_v11 = false
	return _instantiate_legacy_body()


## 安全加载旧素体。任何资源缺失或根节点类型错误都会返回 null，不会实例化空对象。
func _instantiate_legacy_body(model_path: String = MODEL_PATH) -> Node3D:
	var packed: PackedScene
	if model_path == MODEL_PATH and _scene_cache != null:
		packed = _scene_cache
	else:
		if not ResourceLoader.exists(model_path):
			push_error("旧主角模型资源不存在：" + model_path)
			return null
		packed = load(model_path) as PackedScene
		if model_path == MODEL_PATH:
			_scene_cache = packed
	if packed == null:
		push_error("旧主角模型加载失败：" + model_path)
		return null
	var instance := packed.instantiate()
	if not instance is Node3D:
		push_error("旧主角模型根节点不是 Node3D：" + model_path)
		if instance != null:
			instance.free()
		return null
	return instance as Node3D


## v1.1 高模暂时只有单一白色材质且未内嵌贴图；先统一套赛璐璐墨线，保证游戏内可见和受击变色。
func _style_v11_body(inst: Node3D) -> void:
	for mi in _mesh_list(inst):
		if mi is MeshInstance3D and (mi as MeshInstance3D).mesh != null:
			var styled := ModelStyle.style_tree(mi, Color(0.56, 0.59, 0.68), {
				"ink": 0.72,
				"ink_width": 1.45,
				"shade_floor": 0.52,
				"shade_tint": Color(0.40, 0.45, 0.66),
			})
			for m in styled:
				if m is ShaderMaterial and not mats.has(m):
					mats.append(m)


func _build_animations() -> void:
	var cache_key := _animation_cache_key()
	if not _lib_caches.has(cache_key):
		_lib_caches[cache_key] = _load_anim_library(_skeleton_anim_path, skeleton)
	var lib: AnimationLibrary = _lib_caches[cache_key]
	ap = AnimationPlayer.new()
	ap.name = "Anim"
	add_child(ap)
	ap.root_node = ap.get_path_to(self)
	ap.add_animation_library("", lib)


## 缓存键包含骨骼布局，避免 v1.1 与旧素体共用不兼容的动画库。
func _animation_cache_key() -> String:
	var names: PackedStringArray = []
	if skeleton != null:
		for bone_idx in skeleton.get_bone_count():
			names.append(skeleton.get_bone_name(bone_idx))
	names.sort()
	return _skeleton_anim_path + "|" + "|".join(names)


## 将动画轨道重定向到当前骨架；找不到对应骨骼的轨道会被移除，
## 防止 AnimationMixer 在运行时持续输出 couldn't resolve track 警告。
static func _load_anim_library(skeleton_path: String, target_skeleton: Skeleton3D = null) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	for af in ANIM_FILES:
		if not ResourceLoader.exists(af):
			push_warning("动画资源不存在，跳过：" + af)
			continue
		var packed := load(af) as PackedScene
		if packed == null:
			push_warning("动画场景加载失败，跳过：" + af)
			continue
		var src := packed.instantiate()
		if src == null:
			push_warning("动画场景实例化失败，跳过：" + af)
			continue
		var sap := _find_anim_player(src)
		if sap != null:
			for an in sap.get_animation_list():
				var aname := String(an)
				if lib.has_animation(aname):
					continue
				var a: Animation = sap.get_animation(an).duplicate(true)
				a.loop_mode = Animation.LOOP_LINEAR if aname in LOOP_ANIMS else Animation.LOOP_NONE
				for ti in range(a.get_track_count() - 1, -1, -1):
					var tp: String = str(a.track_get_path(ti))
					var colon: int = tp.find(":")
					var bone: String = tp.substr(colon + 1).get_file() if colon >= 0 else tp.get_file()
					if bone.is_empty():
						a.remove_track(ti)
						continue
					var resolved_bone := _resolve_animation_bone(bone, target_skeleton)
					if target_skeleton != null and resolved_bone.is_empty():
						a.remove_track(ti)
						continue
					if resolved_bone.is_empty():
						resolved_bone = bone
					a.track_set_path(ti, NodePath(skeleton_path + ":" + resolved_bone))
				lib.add_animation(aname, a)
		src.free()
	return lib


## 优先精确匹配；兼容 ArmL/ArmR 与 UpperArm.L/UpperArm_R 等常见命名。
static func _resolve_animation_bone(source_bone: String, target_skeleton: Skeleton3D) -> String:
	if target_skeleton == null:
		return source_bone
	if target_skeleton.find_bone(source_bone) >= 0:
		return source_bone
	var normalized := source_bone.to_lower().replace("_", "").replace("-", "").replace(".", "").replace(" ", "")
	if normalized == "arml" or normalized == "armleft":
		var left := _find_side_arm_bone(target_skeleton, true)
		return left
	if normalized == "armr" or normalized == "armright":
		var right := _find_side_arm_bone(target_skeleton, false)
		return right
	return ""


static func _find_side_arm_bone(target_skeleton: Skeleton3D, left_side: bool) -> String:
	var side_tokens: Array[String] = []
	if left_side:
		side_tokens.append("l")
		side_tokens.append("left")
	else:
		side_tokens.append("r")
		side_tokens.append("right")
	var best_name := ""
	for bone_idx in target_skeleton.get_bone_count():
		var candidate := target_skeleton.get_bone_name(bone_idx)
		var normalized := candidate.to_lower().replace("_", "").replace("-", "").replace(".", "").replace(" ", "")
		var has_side := false
		for token in side_tokens:
			if normalized.ends_with(token):
				has_side = true
				break
		if not has_side:
			continue
		if normalized.contains("upperarm"):
			return candidate
		# 只接受 ArmL / Arm_R / LeftArm 等上臂别名；不把 forearm/lowerarm 误当成上臂。
		var is_generic_arm := normalized.begins_with("arm") or normalized.contains("leftarm") or normalized.contains("rightarm")
		if is_generic_arm and best_name.is_empty():
			best_name = candidate
	return best_name


# ================================================================ 主角配件

func _build_hero_gear() -> void:
	if use_v11:
		# v1.1 GLB 已包含发型、围巾、风衣、靴和背剑；暂不叠加 HeroArt 程序化配件，避免重复模型。
		return
	# 主角不再用旧素体拼装：由 HeroArt 在骨骼静止空间里整套重新建模
	# （素体只在 armor_mode=true 的黑甲 BOSS 形态可见；普通形态隐藏旧网格、保留骨架与动作）
	var art := HeroArt.new()
	set_meta("hero_art", art)
	art.build(self)

func _build_hero_hair(head: Node3D, hair: Color, hi: Color, dk: Color) -> void:
	var cap_col: Color = hair.darkened(0.14)
	_sphere(head, Vector3(0.0, 0.222, -0.052), Vector3(0.175, 0.152, 0.176), cap_col)
	_sphere(head, Vector3(0.0, 0.112, -0.108), Vector3(0.148, 0.088, 0.100), cap_col)
	# 后脑垂到后颈的发束
	var back_x: Array = [-0.125, -0.065, 0.0, 0.065, 0.125]
	for i in back_x.size():
		var bx: float = back_x[i]
		var sgn: float = 1.0 if bx >= 0.0 else -1.0
		var pts: Array = [
			Vector3(bx * 0.55, 0.352, -0.03),
			Vector3(bx * 0.95, 0.332, -0.112),
			Vector3(bx * 1.10, 0.272, -0.176),
			Vector3(bx * 1.16, 0.188, -0.206),
			Vector3(bx * 1.20 + sgn * 0.012, 0.092 - 0.022 * float(i % 2), -0.195),
		]
		_add_lock(head, pts, _taper(0.082, 5, 0.16), dk if i % 2 == 0 else hair, Vector3(0.0, 0.15, -1.0), {"thick": 0.58})
	# 后脑上层两束
	_add_lock(head, [Vector3(-0.05, 0.36, -0.075), Vector3(-0.085, 0.33, -0.145), Vector3(-0.115, 0.265, -0.195), Vector3(-0.13, 0.19, -0.21)], _taper(0.07, 4, 0.15), hair, Vector3(-0.3, 0.2, -1.0))
	_add_lock(head, [Vector3(0.05, 0.36, -0.08), Vector3(0.09, 0.325, -0.145), Vector3(0.12, 0.255, -0.19), Vector3(0.15, 0.175, -0.195)], _taper(0.07, 4, 0.15), hair, Vector3(0.3, 0.2, -1.0))
	# 两侧鬓发与侧后发束
	for sx in [-1.0, 1.0]:
		_add_lock(head, [Vector3(sx * 0.10, 0.325, 0.005), Vector3(sx * 0.166, 0.275, -0.015), Vector3(sx * 0.186, 0.19, -0.045), Vector3(sx * 0.168, 0.112, -0.06)], _taper(0.062, 4, 0.2), hair, Vector3(sx, 0.15, 0.1))
		_add_lock(head, [Vector3(sx * 0.105, 0.32, -0.07), Vector3(sx * 0.174, 0.252, -0.115), Vector3(sx * 0.192, 0.16, -0.142), Vector3(sx * 0.162, 0.078, -0.14)], _taper(0.066, 4, 0.18), dk if sx > 0.0 else hair, Vector3(sx, 0.1, -0.4))
		_add_lock(head, [Vector3(sx * 0.152, 0.262, 0.05), Vector3(sx * 0.166, 0.198, 0.062), Vector3(sx * 0.158, 0.135, 0.055)], _taper(0.032, 3, 0.25), dk, Vector3(sx, 0.0, 0.6))
	# 头顶扫向一侧的层叠发束
	_add_lock(head, [Vector3(0.0, 0.366, -0.045), Vector3(-0.022, 0.378, 0.032), Vector3(-0.058, 0.352, 0.094), Vector3(-0.106, 0.305, 0.112)], _taper(0.072, 4, 0.12), hi, Vector3(-0.2, 1.0, 0.3))
	_add_lock(head, [Vector3(0.07, 0.352, -0.01), Vector3(0.042, 0.37, 0.06), Vector3(0.004, 0.352, 0.112), Vector3(-0.02, 0.315, 0.13)], _taper(0.062, 4, 0.12), hair, Vector3(0.2, 1.0, 0.3))
	_add_lock(head, [Vector3(-0.078, 0.35, -0.015), Vector3(-0.104, 0.356, 0.045), Vector3(-0.138, 0.316, 0.088), Vector3(-0.158, 0.262, 0.092)], _taper(0.06, 4, 0.12), hair, Vector3(-0.4, 1.0, 0.3))
	_add_lock(head, [Vector3(0.0, 0.368, -0.085), Vector3(0.024, 0.36, -0.147), Vector3(0.055, 0.316, -0.196), Vector3(0.092, 0.244, -0.203)], _taper(0.072, 4, 0.14), hair, Vector3(0.2, 0.6, -1.0))
	# 头顶从发际线向后梳的 5 束主发（盖住头顶，俯视镜头下也是分束发丝而不是光球）
	var top_x: Array = [-0.106, -0.052, 0.0, 0.052, 0.106]
	for ti in top_x.size():
		var tx: float = top_x[ti]
		var tpts: Array = [
			Vector3(tx * 0.86, 0.326, 0.072),
			Vector3(tx * 0.98, 0.362, 0.022),
			Vector3(tx * 1.02, 0.354, -0.072),
			Vector3(tx * 1.06, 0.304, -0.148),
			Vector3(tx * 1.10, 0.226, -0.192),
		]
		_add_lock(head, tpts, _taper(0.08, 5, 0.18), hi if ti == 1 or ti == 2 else hair, Vector3(0.0, 1.0, 0.0), {"thick": 0.42})
	# 额角两侧往下扫的前层发帘（盖住发帽前缘，只留中间一点额头）
	_add_lock(head, [Vector3(0.064, 0.346, 0.010), Vector3(0.108, 0.318, 0.064), Vector3(0.128, 0.268, 0.110), Vector3(0.122, 0.214, 0.132)], _taper(0.072, 4, 0.15), hair, Vector3(0.3, 0.6, 0.7))
	_add_lock(head, [Vector3(-0.064, 0.346, 0.010), Vector3(-0.110, 0.314, 0.060), Vector3(-0.130, 0.262, 0.104), Vector3(-0.126, 0.208, 0.126)], _taper(0.070, 4, 0.15), hair, Vector3(-0.3, 0.6, 0.7))
	# 头顶翘起的碎发束（给剪影破出尖角）
	_add_lock(head, [Vector3(0.03, 0.36, 0.0), Vector3(0.062, 0.402, 0.03), Vector3(0.098, 0.39, 0.068), Vector3(0.118, 0.352, 0.086)], _taper(0.045, 4, 0.1), hi, Vector3(0.4, 1.0, 0.4))
	_add_lock(head, [Vector3(-0.04, 0.36, -0.03), Vector3(-0.068, 0.395, -0.065), Vector3(-0.102, 0.376, -0.105)], _taper(0.04, 3, 0.1), hair, Vector3(-0.3, 1.0, -0.4))
	# 发际线一排短碎发（把额顶发帽前缘遮成参差发际线，前移到额头表面之外）
	var hairline: Array = [-0.118, -0.082, -0.046, -0.010, 0.026, 0.062, 0.096, 0.124]
	var tip_y: Array = [0.178, 0.196, 0.168, 0.186, 0.162, 0.182, 0.170, 0.190]
	for hi_i in hairline.size():
		var hx: float = hairline[hi_i]
		var hpts: Array = [
			Vector3(hx * 0.86, 0.318, 0.045),
			Vector3(hx * 0.98, 0.278, 0.104),
			Vector3(hx * 1.02 + 0.005, 0.236, 0.138),
			Vector3(hx * 1.01 + 0.010, float(tip_y[hi_i]), 0.152),
		]
		_add_lock(head, hpts, _taper(0.070, 4, 0.14), hi if hi_i % 2 == 0 else hair, Vector3(0.0, 0.45, 1.0), {"thick": 0.44})
	# 头顶加密的细发束（让俯视的金发更密、不露发帽底色）
	for ex in [-0.080, -0.026, 0.026, 0.080]:
		var ep: Array = [
			Vector3(ex * 0.84, 0.306, 0.096),
			Vector3(ex * 0.96, 0.362, 0.040),
			Vector3(ex * 1.0, 0.360, -0.034),
			Vector3(ex * 1.04, 0.326, -0.112),
			Vector3(ex * 1.10, 0.264, -0.168),
		]
		_add_lock(head, ep, _taper(0.050, 5, 0.16), hi if ex < 0.0 else hair, Vector3(0.0, 1.0, 0.1), {"thick": 0.36})
	# 额前斜扫碎刘海（左右交错，尖端点停在眉眼上方）
	var bangs: Array = [
		[[Vector3(0.106, 0.320, 0.064), Vector3(0.062, 0.306, 0.108), Vector3(0.014, 0.280, 0.126), Vector3(-0.036, 0.244, 0.122)], 0.064, hair],
		[[Vector3(0.018, 0.324, 0.080), Vector3(-0.026, 0.298, 0.114), Vector3(-0.062, 0.268, 0.124), Vector3(-0.09, 0.242, 0.118)], 0.052, hi],
		[[Vector3(-0.092, 0.308, 0.062), Vector3(-0.128, 0.280, 0.092), Vector3(-0.152, 0.248, 0.104), Vector3(-0.160, 0.212, 0.096)], 0.048, hair],
		[[Vector3(0.126, 0.296, 0.048), Vector3(0.144, 0.258, 0.082), Vector3(0.145, 0.224, 0.098), Vector3(0.132, 0.196, 0.090)], 0.042, dk],
		[[Vector3(0.052, 0.318, 0.086), Vector3(0.040, 0.288, 0.118), Vector3(0.022, 0.256, 0.128)], 0.038, hair],
		[[Vector3(-0.038, 0.318, 0.084), Vector3(-0.072, 0.296, 0.110), Vector3(-0.102, 0.272, 0.114)], 0.032, dk],
		[[Vector3(0.092, 0.332, 0.046), Vector3(0.068, 0.314, 0.088), Vector3(0.048, 0.29, 0.114), Vector3(0.032, 0.266, 0.126)], 0.050, hi],
		[[Vector3(-0.050, 0.332, 0.056), Vector3(-0.070, 0.308, 0.096), Vector3(-0.085, 0.286, 0.118), Vector3(-0.090, 0.262, 0.126)], 0.046, hair],
		[[Vector3(0.138, 0.292, 0.038), Vector3(0.158, 0.252, 0.060), Vector3(0.162, 0.206, 0.072), Vector3(0.150, 0.166, 0.070)], 0.038, hair],
	]
	for b in bangs:
		var pts2: Array = b[0]
		var bw: float = float(b[1])
		var bc: Color = b[2]
		var adj: Array = []
		for bp in pts2:
			adj.append(Vector3(bp.x, bp.y - 0.070, bp.z + 0.036))
		_add_lock(head, adj, _taper(bw * 1.12, adj.size(), 0.08), bc, Vector3(0.0, 0.25, 1.0), {"thick": 0.46})
	# 两鬓贴脸的小发丝
	_add_lock(head, [Vector3(0.148, 0.235, 0.075), Vector3(0.162, 0.18, 0.082), Vector3(0.152, 0.125, 0.075)], _taper(0.03, 3, 0.2), hi, Vector3(0.6, 0.0, 0.8))
	_add_lock(head, [Vector3(-0.148, 0.238, 0.07), Vector3(-0.164, 0.185, 0.075), Vector3(-0.156, 0.132, 0.068)], _taper(0.03, 3, 0.2), hair, Vector3(-0.6, 0.0, 0.8))


# ================================================================ BOSS 配件（堕落骑士）

func _build_boss_gear() -> void:
	var steel := Color(0.26, 0.28, 0.37)
	var steel_hi := Color(0.42, 0.45, 0.57)
	var steel_dk := Color(0.14, 0.15, 0.21)
	var near_black := Color(0.055, 0.06, 0.09)
	var crimson := Color(0.46, 0.055, 0.075)
	var crimson_dk := Color(0.30, 0.035, 0.055)
	var red_glow := Color(1.0, 0.20, 0.12)
	var gold_dk := Color(0.48, 0.36, 0.16)

	# ----- 角盔：圆顶盔 + 护额/护颊/护颚 + 眼缝红眼 + 后飘红缨 + 弧形弯角 -----
	var head := _bone_attach("Head", "HelmGear")
	if head != null:
		_sphere(head, Vector3(0.0, 0.240, -0.020), Vector3(0.178, 0.152, 0.186), steel)
		_sphere(head, Vector3(0.0, 0.155, -0.055), Vector3(0.166, 0.140, 0.152), steel_dk)
		# 盔顶中脊棱
		_box(head, Vector3(0.0, 0.378, -0.035), Vector3(0.035, 0.05, 0.26), steel_hi, Vector3(8.0, 0.0, 0.0))
		# 护额（V 形眉甲）+ 护鼻梁
		for sx in [-1.0, 1.0]:
			_box(head, Vector3(sx * 0.095, 0.268, 0.148), Vector3(0.155, 0.062, 0.058), steel_hi, Vector3(-14.0, sx * 12.0, sx * 16.0))
		_box(head, Vector3(0.0, 0.243, 0.162), Vector3(0.085, 0.085, 0.06), steel_hi, Vector3(-10.0, 0.0, 0.0))
		_box(head, Vector3(0.0, 0.168, 0.168), Vector3(0.052, 0.21, 0.055), steel_hi, Vector3(-3.0, 0.0, 0.0))
		# 护颊与护颚
		for sx in [-1.0, 1.0]:
			var cheek := _box(head, Vector3(sx * 0.132, 0.118, 0.076), Vector3(0.056, 0.170, 0.135), steel, Vector3(0.0, sx * 12.0, 0.0))
			cheek.name = "CheekGuard"
			_box(head, Vector3(sx * 0.148, 0.182, 0.052), Vector3(0.05, 0.06, 0.10), steel_hi, Vector3(0.0, sx * 14.0, 0.0))
		_box(head, Vector3(0.0, 0.048, 0.108), Vector3(0.175, 0.065, 0.10), steel_dk, Vector3(10.0, 0.0, 0.0))
		# 黑眼缝 + 发光的红眼
		_box(head, Vector3(0.0, 0.198, 0.148), Vector3(0.226, 0.052, 0.055), near_black, Vector3(-6.0, 0.0, 0.0))
		for sx in [-1.0, 1.0]:
			var eye := _sphere_emissive(head, Vector3(sx * 0.056, 0.198, 0.176), Vector3(0.030, 0.015, 0.018), red_glow, 2.6)
			if eye != null:
				eye.name = "RedEye"
		# 盔顶红缨（三束向后垂落）
		_add_lock(head, [Vector3(0.0, 0.378, 0.035), Vector3(0.0, 0.425, -0.035), Vector3(-0.012, 0.41, -0.135), Vector3(-0.028, 0.335, -0.225), Vector3(-0.045, 0.225, -0.27)], _taper(0.095, 5, 0.12), crimson_dk, Vector3(0.0, 0.2, 1.0), {"thick": 0.52})
		_add_lock(head, [Vector3(0.028, 0.372, 0.02), Vector3(0.045, 0.405, -0.055), Vector3(0.052, 0.37, -0.15), Vector3(0.05, 0.285, -0.215)], _taper(0.07, 4, 0.12), crimson, Vector3(0.2, 0.2, 1.0), {"thick": 0.5})
		_add_lock(head, [Vector3(-0.03, 0.368, 0.01), Vector3(-0.058, 0.395, -0.06), Vector3(-0.078, 0.34, -0.145), Vector3(-0.092, 0.26, -0.195)], _taper(0.062, 4, 0.12), crimson, Vector3(-0.3, 0.2, 1.0), {"thick": 0.5})
		# 左右弯角：光滑收尖的弧角 + 根部箍环
		for sx in [-1.0, 1.0]:
			var hpts: Array = [
				Vector3(sx * 0.150, 0.305, 0.0),
				Vector3(sx * 0.238, 0.365, -0.008),
				Vector3(sx * 0.335, 0.448, -0.004),
				Vector3(sx * 0.405, 0.558, 0.018),
				Vector3(sx * 0.435, 0.690, 0.045),
			]
			var horn := _add_lock(head, hpts, [0.108, 0.098, 0.078, 0.052, 0.016], steel_hi, Vector3(0.0, 0.0, 1.0), {"thick": 0.88, "segs": 8, "ink": 0.82})
			if sx < 0.0:
				horn.name = "Horn"
			var hr := TorusMesh.new()
			hr.inner_radius = 0.042
			hr.outer_radius = 0.068
			hr.rings = 12
			hr.ring_segments = 6
			var hri := _add_mesh(head, hr, Vector3(sx * 0.178, 0.322, -0.002), gold_dk, {"ink": 0.82})
			hri.rotation_degrees = Vector3(0.0, 0.0, -sx * 55.0)

	# ----- 胸甲 / 肩甲 / 披风 / 腰带（挂 spine_03）-----
	var chest := _bone_attach("spine_03", "ArmorChest")
	if chest != null:
		# 护颈圈
		_add_mesh(chest, _cloth_ring_mesh(0.150, 0.132, 0.040, 0.038, 1, 0.0, 0.0, 0.0, 24, 8), Vector3(0.0, 0.226, 0.0), steel_dk, {"ink": 0.84, "shade_floor": 0.56})
		# 弧形胸甲 + 中脊 + 下缘护腹甲片
		var bp := _add_mesh(chest, _breastplate_mesh(0.315, 0.255, 0.30, 0.075), Vector3(0.0, 0.095, 0.118), steel, {"ink": 0.84, "shade_floor": 0.56})
		bp.name = "Breastplate"
		# 背甲（盖住素体后背）+ 中脊 + 肩胛护板
		_add_mesh(chest, _breastplate_mesh(0.31, 0.25, 0.30, 0.058), Vector3(0.0, 0.095, -0.088), steel_dk, {"ink": 0.84, "shade_floor": 0.56}, Vector3(0.0, 180.0, 0.0))
		_box(chest, Vector3(0.0, 0.095, -0.152), Vector3(0.024, 0.27, 0.02), steel)
		for sx in [-1.0, 1.0]:
			_sphere(chest, Vector3(sx * 0.145, 0.195, -0.105), Vector3(0.095, 0.115, 0.06), steel, Vector3(0.0, sx * 28.0, 0.0))
		_box(chest, Vector3(0.0, 0.095, 0.196), Vector3(0.022, 0.27, 0.02), steel_hi)
		var sigil := _box_emissive(chest, Vector3(0.0, 0.118, 0.204), Vector3(0.048, 0.048, 0.016), red_glow, 1.4)
		sigil.rotation_degrees = Vector3(0.0, 0.0, 45.0)
		sigil.name = "ChestSigil"
		# 腹甲横片 + 暗金铆钉
		_box(chest, Vector3(0.0, -0.070, 0.148), Vector3(0.255, 0.062, 0.055), steel_dk, Vector3(-8.0, 0.0, 0.0))
		for sx in [-1.0, 1.0]:
			_sphere(chest, Vector3(sx * 0.105, -0.070, 0.176), Vector3(0.016, 0.016, 0.012), gold_dk)
		# 层叠肩甲：上大片弧甲 + 下片弧甲 + 外侧尖刺
		for sx in [-1.0, 1.0]:
			var arc1: Array = [Vector3(sx * 0.145, 0.232, 0.0), Vector3(sx * 0.225, 0.292, 0.0), Vector3(sx * 0.315, 0.288, 0.0), Vector3(sx * 0.388, 0.236, 0.0)]
			var pad := _add_lock(chest, arc1, [0.18, 0.285, 0.27, 0.15], steel, Vector3(0.0, -1.0, 0.0), {"thick": 0.30, "segs": 8, "ink": 0.84, "shade_floor": 0.56})
			if sx < 0.0:
				pad.name = "Pauldron"
			var arc2: Array = [Vector3(sx * 0.205, 0.205, 0.0), Vector3(sx * 0.292, 0.245, 0.0), Vector3(sx * 0.368, 0.214, 0.0), Vector3(sx * 0.405, 0.158, 0.0)]
			_add_lock(chest, arc2, [0.25, 0.30, 0.255, 0.14], steel_dk, Vector3(0.0, -1.0, 0.0), {"thick": 0.26, "segs": 8, "ink": 0.84, "shade_floor": 0.54})
			# 肩甲上缘暗金饰条
			var arc3: Array = [Vector3(sx * 0.235, 0.302, 0.0), Vector3(sx * 0.322, 0.296, 0.0), Vector3(sx * 0.392, 0.248, 0.0)]
			_add_lock(chest, arc3, [0.20, 0.18, 0.10], gold_dk, Vector3(0.0, -1.0, 0.0), {"thick": 0.42, "segs": 6, "ink": 0.82})
			_cone(chest, Vector3(sx * 0.362, 0.330, 0.0), 0.044, 0.24, steel_hi, Vector3(0.0, 0.0, sx * 42.0))
			# 披风搭扣
			_sphere(chest, Vector3(sx * 0.205, 0.235, -0.105), Vector3(0.046, 0.046, 0.032), steel_hi)
		# 腰带 + 菱形红宝石扣
		_torus(chest, Vector3(0.0, -0.045, 0.0), Vector3(1.0, 0.9, 0.82), steel_dk, 0.185, 0.238)
		_sphere_emissive(chest, Vector3(0.0, -0.045, 0.178), Vector3(0.034, 0.045, 0.022), red_glow, 1.4)
		# 腹甲甲裙（腰带往下层层叠片，盖住素体腹部）
		var fauld := _add_mesh(chest, _coat_mesh(-0.04, -0.32, 0.218, 0.162, 0.238, 0.178, deg_to_rad(5.0), 24, 2), Vector3.ZERO, steel_dk, {"ink": 0.84, "shade_floor": 0.56})
		fauld.name = "Fauld"
		for fy in [-0.125, -0.215]:
			_box(chest, Vector3(0.0, fy, 0.168), Vector3(0.245, 0.052, 0.045), steel, Vector3(-6.0, 0.0, 0.0))
			for sx in [-1.0, 1.0]:
				_sphere(chest, Vector3(sx * 0.10, fy, 0.192), Vector3(0.016, 0.016, 0.012), gold_dk)
		# 背后的暗红残破披风（动态，多列破边）
		_cape_node = Node3D.new()
		_cape_node.name = "Cape"
		_cape_node.position = Vector3(0.0, 0.222, -0.148)
		chest.add_child(_cape_node)
		_cape_mesh = ArrayMesh.new()
		var cmi := MeshInstance3D.new()
		cmi.name = "CapeMesh"
		cmi.mesh = _cape_mesh
		cmi.material_override = _make_mat(crimson, {"ink": 0.74, "shade_floor": 0.58})
		_cape_node.add_child(cmi)
		_rebuild_cape(0.0)

	# ----- 腿甲 / 战裙 / 腰甲片（挂 pelvis）-----
	var pelvis := _bone_attach("pelvis", "ArmorLegs")
	if pelvis != null:
		# 暗红战裙（前开衩）
		var skirt := _add_mesh(pelvis, _coat_mesh(0.0, -0.40, 0.225, 0.185, 0.315, 0.255, deg_to_rad(18.0), 26, 3), Vector3.ZERO, crimson_dk, {"ink": 0.78, "shade_floor": 0.58})
		skirt.name = "TassetSkirt"
		# 四片钢制腰甲（前左右 + 两侧），带暗金铆钉
		for ang_deg in [-32.0, 32.0, -82.0, 82.0, -138.0, 138.0]:
			var ang: float = deg_to_rad(ang_deg)
			var out := Vector3(cos(ang), 0.0, sin(ang))
			var r0: float = 0.245
			var p0 := Vector3(out.x * r0 * 1.15, -0.055, out.z * r0 * 0.86)
			var p1 := Vector3(out.x * r0 * 1.32, -0.20, out.z * r0 * 0.92)
			var p2 := Vector3(out.x * r0 * 1.42, -0.35, out.z * r0 * 0.96)
			var plate := _add_lock(pelvis, [p0, p1, p2], [0.20, 0.185, 0.13], steel if ang_deg > 0.0 else steel_dk, out, {"thick": 0.20, "segs": 6, "ink": 0.84, "shade_floor": 0.56})
			plate.name = "Tasset"
			_sphere(pelvis, p0 + out * 0.028 + Vector3(0.0, -0.015, 0.0), Vector3(0.018, 0.018, 0.014), gold_dk)
		# 护膝
		for sx in [-1.0, 1.0]:
			_sphere(pelvis, Vector3(sx * 0.115, -0.405, 0.080), Vector3(0.088, 0.108, 0.095), steel_hi)
			_sphere(pelvis, Vector3(sx * 0.115, -0.455, 0.105), Vector3(0.058, 0.05, 0.05), steel)

	# ----- 上臂甲 / 护臂 / 大腿甲 / 胫甲 -----
	for side in ["l", "r"]:
		var ua := _bone_attach("upperarm_" + side, "Rerebrace_" + side)
		if ua != null:
			var ucm := CylinderMesh.new()
			ucm.top_radius = 0.082
			ucm.bottom_radius = 0.070
			ucm.height = 0.22
			ucm.radial_segments = 10
			ucm.rings = 1
			_add_mesh(ua, ucm, Vector3(0.0, 0.105, 0.0), steel_dk, {"ink": 0.82, "shade_floor": 0.56})
			_box(ua, Vector3(0.0, 0.10, 0.078), Vector3(0.032, 0.19, 0.03), steel_hi)
			var ur := TorusMesh.new()
			ur.inner_radius = 0.065
			ur.outer_radius = 0.088
			ur.rings = 12
			ur.ring_segments = 6
			_add_mesh(ua, ur, Vector3(0.0, 0.195, 0.0), gold_dk, {"ink": 0.82, "shade_floor": 0.56})
		var th := _bone_attach("thigh_" + side, "Cuisse_" + side)
		if th != null:
			var tcm := CylinderMesh.new()
			tcm.top_radius = 0.104
			tcm.bottom_radius = 0.088
			tcm.height = 0.38
			tcm.radial_segments = 10
			tcm.rings = 1
			_add_mesh(th, tcm, Vector3(0.0, 0.215, 0.006), steel_dk, {"ink": 0.82, "shade_floor": 0.56})
			_box(th, Vector3(0.0, 0.205, 0.092), Vector3(0.034, 0.33, 0.035), steel_hi)
			var tr := TorusMesh.new()
			tr.inner_radius = 0.082
			tr.outer_radius = 0.105
			tr.rings = 12
			tr.ring_segments = 6
			_add_mesh(th, tr, Vector3(0.0, 0.055, 0.006), gold_dk, {"ink": 0.82, "shade_floor": 0.56})
		var fa := _bone_attach("lowerarm_" + side, "Gauntlet_" + side)
		if fa != null:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.055
			cm.bottom_radius = 0.068
			cm.height = 0.185
			cm.radial_segments = 10
			cm.rings = 1
			_add_mesh(fa, cm, Vector3(0.0, 0.13, 0.0), steel, {"ink": 0.82, "shade_floor": 0.56})
			var ring := TorusMesh.new()
			ring.inner_radius = 0.050
			ring.outer_radius = 0.072
			ring.rings = 12
			ring.ring_segments = 6
			_add_mesh(fa, ring, Vector3(0.0, 0.205, 0.0), steel_dk, {"ink": 0.82, "shade_floor": 0.56})
			_add_mesh(fa, ring, Vector3(0.0, 0.052, 0.0), gold_dk, {"ink": 0.82, "shade_floor": 0.56})
			_cone(fa, Vector3(0.0, 0.022, -0.045), 0.035, 0.12, steel_hi, Vector3(-70.0, 0.0, 0.0))
		var sa := _bone_attach("calf_" + side, "Greave_" + side)
		if sa != null:
			# 膝甲（圆顶护膝 + 尖凸 + 侧翼）
			_sphere(sa, Vector3(0.0, -0.015, 0.050), Vector3(0.098, 0.112, 0.105), steel)
			_sphere(sa, Vector3(0.0, -0.015, 0.092), Vector3(0.060, 0.072, 0.060), steel_hi)
			_cone(sa, Vector3(0.0, -0.008, 0.125), 0.032, 0.11, steel_hi, Vector3(90.0, 0.0, 0.0))
			for sx in [-1.0, 1.0]:
				_sphere(sa, Vector3(sx * 0.088, -0.01, 0.032), Vector3(0.038, 0.085, 0.062), steel_hi)
			var gm := CylinderMesh.new()
			gm.top_radius = 0.080
			gm.bottom_radius = 0.084
			gm.height = 0.40
			gm.radial_segments = 10
			gm.rings = 1
			_add_mesh(sa, gm, Vector3(0.0, 0.225, 0.012), steel_dk, {"ink": 0.82, "shade_floor": 0.56})
			_box(sa, Vector3(0.0, 0.225, 0.092), Vector3(0.032, 0.37, 0.035), steel_hi)
			var kr := TorusMesh.new()
			kr.inner_radius = 0.060
			kr.outer_radius = 0.082
			kr.rings = 12
			kr.ring_segments = 6
			_add_mesh(sa, kr, Vector3(0.0, 0.052, 0.012), gold_dk, {"ink": 0.82, "shade_floor": 0.56})

	# ----- 巨剑（挂 hand_r）-----
	var hand := _bone_attach("hand_r", "GreatSwordHand")
	if hand != null:
		_build_sword(hand, true)


# ================================================================ 剑

func _build_sword(hand: BoneAttachment3D, great: bool) -> void:
	var steel := Color(0.56, 0.62, 0.74)
	var steel_hi := Color(0.72, 0.78, 0.88)
	var steel_dk := Color(0.34, 0.38, 0.50)
	var dark := Color(0.20, 0.22, 0.30)
	var gold := Color(0.62, 0.465, 0.205)
	var grip_col := Color(0.21, 0.13, 0.085)
	var red := Color(0.86, 0.14, 0.10)
	var root := Node3D.new()
	root.name = "GreatSword" if great else "Sword"
	root.position = Vector3(0.0, 0.085, 0.0)
	root.rotation_degrees = Vector3(0.0, 0.0, -90.0)   # 剑身沿手骨 +X（静止姿态里朝上）
	hand.add_child(root)
	var k: float = 1.55 if great else 1.0
	var bw: float = 0.175 if great else 0.092
	var bl: float = 1.46 if great else 1.04
	var th: float = 0.040 if great else 0.026
	var blade_col: Color = steel_dk if great else steel
	# 剑身：菱形截面、收腰、剑尖，独立平面法线
	_add_mesh(root, _blade_mesh(bl, bw, th), Vector3(0.0, 0.16, 0.0), blade_col, {"ink": 0.82, "shade_floor": 0.64})
	# 血槽 / 发光铭文
	if great:
		var rune := _box_emissive(root, Vector3(0.0, 0.16 + bl * 0.44, 0.0), Vector3(bw * 0.16, bl * 0.50, th + 0.010), red, 2.2)
		if rune != null:
			rune.name = "Rune"
	else:
		_box(root, Vector3(0.0, 0.16 + bl * 0.45, 0.0), Vector3(bw * 0.14, bl * 0.55, th + 0.006), Color(0.90, 0.93, 0.98))
	# 护手：弧形护格 + 圆球端头 + 中心宝石
	var guard_col: Color = gold if not great else dark
	if great:
		for sx in [-1.0, 1.0]:
			var q: Array = [Vector3(0.0, 0.135, 0.0), Vector3(sx * 0.10, 0.14, 0.0), Vector3(sx * 0.18, 0.17, 0.0), Vector3(sx * 0.23, 0.23, 0.0)]
			_add_lock(root, q, [0.085, 0.078, 0.062, 0.042], guard_col, Vector3(0.0, 0.0, 1.0), {"thick": 0.75, "ink": 0.82})
			_sphere(root, Vector3(sx * 0.23, 0.23, 0.0), Vector3(0.042, 0.042, 0.042), steel_hi)
		_box(root, Vector3(0.0, 0.135, 0.0), Vector3(0.15, 0.085, 0.11), dark)
		var gem := _sphere_emissive(root, Vector3(0.0, 0.135, 0.062), Vector3(0.032, 0.048, 0.026), red, 2.0)
		if gem != null:
			gem.name = "GuardGem"
	else:
		for sx in [-1.0, 1.0]:
			var q2: Array = [Vector3(0.0, 0.132, 0.0), Vector3(sx * 0.085, 0.128, 0.0), Vector3(sx * 0.15, 0.155, 0.0), Vector3(sx * 0.185, 0.205, 0.0)]
			_add_lock(root, q2, [0.068, 0.060, 0.046, 0.028], guard_col, Vector3(0.0, 0.0, 1.0), {"thick": 0.8, "ink": 0.8})
			_sphere(root, Vector3(sx * 0.185, 0.205, 0.0), Vector3(0.028, 0.028, 0.028), guard_col)
		_box(root, Vector3(0.0, 0.132, 0.0), Vector3(0.10, 0.074, 0.085), guard_col)
		_sphere(root, Vector3(0.0, 0.132, 0.0), Vector3(0.034, 0.034, 0.05), Color(0.55, 0.12, 0.11))
	# 握柄 + 缠绳环 + 多面剑首
	var gh: float = 0.24 * k
	var grip := CylinderMesh.new()
	grip.top_radius = 0.027 * k
	grip.bottom_radius = 0.031 * k
	grip.height = gh
	grip.radial_segments = 10
	_add_mesh(root, grip, Vector3(0.0, 0.10 - gh * 0.5, 0.0), grip_col, {"ink": 0.78})
	for j in 4:
		var tr := TorusMesh.new()
		tr.inner_radius = 0.026 * k
		tr.outer_radius = 0.035 * k
		tr.rings = 10
		tr.ring_segments = 6
		var tri := _add_mesh(root, tr, Vector3(0.0, 0.10 - gh * (0.18 + 0.2 * float(j)), 0.0), grip_col.lightened(0.12), {"ink": 0.76})
		tri.scale = Vector3(1.0, 0.55, 1.0)
	var pom := SphereMesh.new()
	pom.radius = 1.0
	pom.height = 2.0
	pom.radial_segments = 6
	pom.rings = 3
	var pmi := _add_mesh(root, pom, Vector3(0.0, 0.10 - gh - 0.016 * k, 0.0), gold if not great else dark, {"ink": 0.82, "shade_floor": 0.64})
	pmi.scale = Vector3(0.052, 0.062, 0.052) * k


# ================================================================ 飘带 / 披风网格

func _rebuild_ribbon(mesh: ArrayMesh, segs: int, length: float, w0: float, w1: float, droop: float, t: float) -> void:
	var cols: int = 3
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var tip_off: Array = [0.055, 0.006, 0.085]
	for i in segs + 1:
		var f: float = float(i) / float(segs)
		var w: float = lerpf(w0, w1, f) * (1.0 - 0.28 * f * f * f)
		for c in cols:
			var u: float = float(c) / float(cols - 1) * 2.0 - 1.0
			var ff: float = f + float(tip_off[c]) * pow(f, 6.0) / length
			var z: float = -length * ff
			var y: float = -droop * pow(f, 1.6) + sin(t * 5.0 - f * 4.2) * 0.055 * f + sin(t * 2.3 - f * 2.0) * 0.028 * f
			y += absf(u) * 0.018 * sin(t * 3.6 - f * 5.0) * f
			var xc: float = sin(t * 3.1 - f * 3.0) * 0.085 * f
			var x: float = xc + u * w * 0.5
			var bulge: float = 0.032 * sin(f * 6.2 + t * 2.0) * f * (1.0 - u * u)
			verts.append(Vector3(x, y, z + bulge))
			normals.append(Vector3(u * 0.25, 0.88, -0.4).normalized())
	for i in segs:
		for c in cols - 1:
			var a: int = i * cols + c
			var b: int = a + 1
			var d: int = (i + 1) * cols + c
			var e: int = d + 1
			idx.append_array([a, d, b, b, d, e])
	_apply_mesh(mesh, verts, normals, idx)


func _rebuild_ribbon_cloth(mesh: ArrayMesh, segs: int, length: float, w0: float, w1: float, droop: float, t: float) -> void:
	var cols: int = 5
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var tip_off: Array = [0.04, 0.16, 0.01, 0.12, 0.05]
	for i in segs + 1:
		var f: float = float(i) / float(segs)
		var w: float = lerpf(w0, w1, f)
		for c in cols:
			var u: float = float(c) / float(cols - 1) * 2.0 - 1.0
			var ff: float = f + float(tip_off[c]) * pow(f, 7.0) / length
			var z: float = -length * (ff - 0.34 * pow(ff, 2.0))
			var y: float = -droop * pow(f, 1.35) + sin(t * 3.4 - f * 3.6) * 0.06 * f
			y += absf(u) * 0.028 * sin(t * 2.7 - f * 5.2) * f
			var xc: float = sin(t * 2.2 - f * 2.4) * 0.075 * f
			var x: float = xc + u * w * 0.5
			var bulge: float = 0.05 * sin(f * 4.8 + t * 1.2 + u * 1.4) * f * (1.0 - 0.5 * u * u)
			verts.append(Vector3(x, y, z + bulge))
			normals.append(Vector3(u * 0.35, 0.72, -0.62).normalized())
	for i in segs:
		for c in cols - 1:
			var a: int = i * cols + c
			var b: int = a + 1
			var d: int = (i + 1) * cols + c
			var e: int = d + 1
			idx.append_array([a, d, b, b, d, e])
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
	if has_meta("scarf_tail2_mesh"):
		var art = get_meta("hero_art", null)
		if art != null:
			art._rebuild_secondary_tail(get_meta("scarf_tail2_mesh") as ArrayMesh, _time)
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


# ================================================================ 自建网格（更细的造型：发束 / 布卷 / 风衣 / 剑身 / 胸甲）

func _add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, col: Color, opts: Dictionary = {}, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = _make_mat(col, opts)
	parent.add_child(mi)
	return mi


func _taper(w0: float, n: int, tip: float = 0.04) -> Array:
	var out: Array = []
	for i in n:
		var f: float = float(i) / float(maxi(n - 1, 1))
		var w: float
		if f < 0.55:
			w = lerpf(w0, w0 * 0.88, f / 0.55)
		else:
			w = lerpf(w0 * 0.88, w0 * tip, pow((f - 0.55) / 0.45, 1.35))
		out.append(w)
	return out


func _add_lock(parent: Node3D, pts: Array, widths: Array, col: Color, ref: Vector3, opts: Dictionary = {}) -> MeshInstance3D:
	var thick: float = float(opts.get("thick", 0.55))
	var segs: int = int(opts.get("segs", 6))
	var mesh := _lock_mesh(pts, widths, thick, ref, segs)
	var mat_opts := {"ink": float(opts.get("ink", 0.80)), "shade_floor": float(opts.get("shade_floor", 0.62))}
	return _add_mesh(parent, mesh, Vector3.ZERO, col, mat_opts)


## 沿路径放样的扁椭圆束（头发 / 布褶 / 角 / 护手）：pts 路径点，widths 每点宽度，thick_ratio 厚度比
func _lock_mesh(pts: Array, widths: Array, thick_ratio: float, ref: Vector3, segs: int = 6) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var n: int = pts.size()
	for i in n:
		var p: Vector3 = pts[i]
		var t: Vector3
		if i == 0:
			t = (Vector3(pts[1]) - p).normalized()
		elif i == n - 1:
			t = (p - Vector3(pts[i - 1])).normalized()
		else:
			t = (Vector3(pts[i + 1]) - Vector3(pts[i - 1])).normalized()
		var rf: Vector3 = ref
		var side: Vector3 = t.cross(rf)
		if side.length() < 0.02:
			side = t.cross(Vector3.RIGHT)
			if side.length() < 0.02:
				side = t.cross(Vector3.UP)
		side = side.normalized()
		var nrm: Vector3 = side.cross(t).normalized()
		var w: float = maxf(float(widths[i]) * 0.5, 0.002)
		var h: float = maxf(w * thick_ratio, 0.002)
		for k in segs:
			var a: float = TAU * float(k) / float(segs)
			verts.append(p + side * (cos(a) * w) + nrm * (sin(a) * h))
			normals.append((side * (cos(a) / w) + nrm * (sin(a) / h)).normalized())
	for i in n - 1:
		for k in segs:
			var a0: int = i * segs + k
			var a1: int = i * segs + (k + 1) % segs
			var b0: int = (i + 1) * segs + k
			var b1: int = (i + 1) * segs + (k + 1) % segs
			idx.append_array([a0, a1, b0, a1, b1, b0])
	var m := ArrayMesh.new()
	_apply_mesh(m, verts, normals, idx)
	return m


## 带褶皱的环形布卷（围巾）：rx/rz 环半径，tube_r/tube_h 布卷厚/高，fold_n/fold_amp 褶皱数/幅度
func _cloth_ring_mesh(rx: float, rz: float, tube_r: float, tube_h: float, fold_n: float, fold_amp: float, phase: float, wave_y: float, segs: int = 30, tube_segs: int = 8) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in segs:
		var th: float = TAU * float(i) / float(segs)
		var out := Vector3(cos(th), 0.0, sin(th)).normalized()
		var center := Vector3(cos(th) * rx, wave_y * sin(fold_n * th + phase), sin(th) * rz)
		var fold: float = 1.0 + fold_amp * sin(fold_n * th + phase)
		for k in tube_segs:
			var ph: float = TAU * float(k) / float(tube_segs)
			var vert: float = sin(ph) * tube_h * (1.0 + 0.12 * cos(2.0 * th + phase))
			verts.append(center + out * (cos(ph) * tube_r * fold) + Vector3.UP * vert)
			normals.append((out * cos(ph) + Vector3.UP * (sin(ph) * tube_r / tube_h)).normalized())
	for i in segs:
		var i2: int = (i + 1) % segs
		for k in tube_segs:
			var k2: int = (k + 1) % tube_segs
			var a0: int = i * tube_segs + k
			var a1: int = i * tube_segs + k2
			var b0: int = i2 * tube_segs + k
			var b1: int = i2 * tube_segs + k2
			idx.append_array([a0, b0, a1, a1, b0, b1])
	var m := ArrayMesh.new()
	_apply_mesh(m, verts, normals, idx)
	return m


## 开前襟的喇叭风衣下摆：gap_rad 为前襟开口角（+Z 为正前），后摆略长、下摆有垂褶
func _coat_mesh(top_y: float, bot_y: float, top_rx: float, top_rz: float, bot_rx: float, bot_rz: float, gap_rad: float, cols: int, rows: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var a0: float = PI * 0.5 + gap_rad * 0.5
	var a1: float = PI * 0.5 + TAU - gap_rad * 0.5
	for c in cols + 1:
		var th: float = lerpf(a0, a1, float(c) / float(cols))
		for r in rows + 1:
			var f: float = float(r) / float(rows)
			var flare: float = pow(f, 0.82)
			var rx: float = lerpf(top_rx, bot_rx, flare)
			var rz: float = lerpf(top_rz, bot_rz, flare)
			var folds: float = 1.0 + 0.05 * f * sin(6.0 * th + 0.7)
			var y: float = lerpf(top_y, bot_y, f) - 0.075 * f * pow(maxf(-sin(th), 0.0), 1.6)
			verts.append(Vector3(cos(th) * rx * folds, y, sin(th) * rz * folds))
			normals.append(Vector3(cos(th) / maxf(rx, 0.02), 0.10, sin(th) / maxf(rz, 0.02)).normalized())
	for c in cols:
		for r in rows:
			var i00: int = c * (rows + 1) + r
			var i01: int = i00 + 1
			var i10: int = i00 + (rows + 1)
			var i11: int = i10 + 1
			idx.append_array([i00, i10, i01, i01, i10, i11])
	var m := ArrayMesh.new()
	_apply_mesh(m, verts, normals, idx)
	return m


## 弧面胸甲：横向拱起、上宽下窄，带中脊，朝 +Z 凸出
func _breastplate_mesh(w_top: float, w_bot: float, h: float, bulge: float) -> ArrayMesh:
	var cols: int = 10
	var rows: int = 4
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	for c in cols + 1:
		var u: float = float(c) / float(cols) * 2.0 - 1.0
		for r in rows + 1:
			var f: float = float(r) / float(rows)
			var w: float = lerpf(w_top, w_bot, f)
			var x: float = u * w * 0.5
			var y: float = h * 0.5 - f * h
			var z: float = bulge * pow(maxf(1.0 - u * u, 0.0), 0.82) * (0.84 + 0.16 * sin(f * PI))
			z += 0.014 * (1.0 - absf(u))
			verts.append(Vector3(x, y, z))
			normals.append(Vector3(u * 0.85, (f - 0.5) * 0.25, 1.0).normalized())
	for c in cols:
		for r in rows:
			var i00: int = c * (rows + 1) + r
			var i01: int = i00 + 1
			var i10: int = i00 + (rows + 1)
			var i11: int = i10 + 1
			idx.append_array([i00, i10, i01, i01, i10, i11])
	var m := ArrayMesh.new()
	_apply_mesh(m, verts, normals, idx)
	return m


## 菱形截面剑身：收腰 + 剑尖，独立面法线（棱线硬边）
func _blade_mesh(length: float, width: float, thickness: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var levels: Array = [[0.0, 1.0, 1.0], [0.55, 1.0, 1.0], [0.78, 0.95, 0.92], [0.90, 0.70, 0.75], [0.965, 0.32, 0.45]]
	var rings: Array = []
	for lv in levels:
		var f: float = float(lv[0])
		var w: float = width * float(lv[1])
		var th: float = thickness * float(lv[2])
		var y: float = length * f
		rings.append([Vector3(-w * 0.5, y, 0.0), Vector3(0.0, y, th * 0.5), Vector3(w * 0.5, y, 0.0), Vector3(0.0, y, -th * 0.5)])
	var apex := Vector3(0.0, length * 1.035, 0.0)
	# 四个侧面
	for ri in rings.size() - 1:
		var ra: Array = rings[ri]
		var rb: Array = rings[ri + 1]
		for k in 4:
			var k2: int = (k + 1) % 4
			var pa: Vector3 = ra[k]
			var pb: Vector3 = ra[k2]
			var pc: Vector3 = rb[k2]
			var pd: Vector3 = rb[k]
			var nrm: Vector3 = (pb - pa).cross(pd - pa).normalized()
			var mid: Vector3 = (pa + pb + pc + pd) * 0.25 - Vector3(0.0, mid_y(pa.y, pd.y), 0.0)
			if nrm.dot(mid) < 0.0:
				nrm = -nrm
			var base: int = verts.size()
			for v in [pa, pb, pc, pd]:
				verts.append(v)
				normals.append(nrm)
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	# 剑尖
	var last: Array = rings[rings.size() - 1]
	for k in 4:
		var k2: int = (k + 1) % 4
		var pa2: Vector3 = last[k]
		var pb2: Vector3 = last[k2]
		var nrm2: Vector3 = (pb2 - pa2).cross(apex - pa2).normalized()
		var mid2: Vector3 = (pa2 + pb2 + apex) / 3.0 - Vector3(0.0, mid_y(pa2.y, apex.y), 0.0)
		if nrm2.dot(mid2) < 0.0:
			nrm2 = -nrm2
		var base2: int = verts.size()
		for v in [pa2, pb2, apex]:
			verts.append(v)
			normals.append(nrm2)
		idx.append_array([base2, base2 + 1, base2 + 2])
	var m := ArrayMesh.new()
	_apply_mesh(m, verts, normals, idx)
	return m


func mid_y(a: float, b: float) -> float:
	return (a + b) * 0.5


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