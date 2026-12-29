class_name MonsterArt
extends Node3D
## 逐层重制的怪物外观：按大层主题（0 王都 / 1 精灵之森 / 2 矮人国 / 3 女巫谷 / 4 魔王城）
## 与怪物种类（史莱姆 / 蝠 / 法师 / 暴徒 / 大 BOSS）程序化建模，每层都有符合设定的专属造型。
## 仍然统一走 enemy_model.gdshader（主题染色 / 受击闪白 / 红蓝蓄力脉冲由 enemy.gd 驱动），
## 并用内置 AnimationPlayer 提供 idle/move/attack/hurt/death 动作。

var mats: Array[ShaderMaterial] = []
var ap: AnimationPlayer = null

var _cache: Dictionary = {}
var _shader: Shader = preload("res://assets/shaders/enemy_model.gdshader")
var _theme: int = 0
var _kind: int = 0
var _elite: bool = false
var _big: bool = false
var _h: float = 1.5
var _design_h: float = 1.0
var _dname: String = ""
var body: Node3D = null
var _wing_nodes: Array = []
var _arm_nodes: Array = []

const PALS: Array = [
	{ # 0 王都 —— 石墙、卫兵钢甲、王室蓝、暗红披风、旧金
		"steel": Color(0.50, 0.55, 0.64), "steel_hi": Color(0.70, 0.74, 0.82), "steel_dk": Color(0.25, 0.28, 0.36),
		"cloth": Color(0.12, 0.19, 0.42), "cloth_hi": Color(0.21, 0.30, 0.58), "crimson": Color(0.56, 0.075, 0.08),
		"gold": Color(0.63, 0.47, 0.20), "wood": Color(0.31, 0.21, 0.13), "glow": Color(1.0, 0.76, 0.28),
		"moss": Color(0.36, 0.47, 0.24), "bone": Color(0.84, 0.80, 0.70), "skin": Color(0.84, 0.66, 0.53), "dark": Color(0.11, 0.12, 0.17),
	},
	{ # 1 精灵之森 —— 树皮、苔藓、嫩叶、琥珀树液、腐化紫斑
		"leaf": Color(0.20, 0.44, 0.18), "leaf_hi": Color(0.44, 0.67, 0.24), "bark": Color(0.31, 0.225, 0.135),
		"bark_dk": Color(0.185, 0.13, 0.08), "bark_hi": Color(0.43, 0.32, 0.20), "glow": Color(0.60, 1.0, 0.42),
		"moss": Color(0.34, 0.55, 0.22), "amber": Color(0.80, 0.49, 0.11), "amber_hi": Color(0.96, 0.73, 0.28),
		"flower": Color(0.94, 0.85, 0.90), "corrupt": Color(0.43, 0.20, 0.50), "corrupt_hi": Color(0.72, 0.38, 0.78),
		"dark": Color(0.075, 0.095, 0.075), "bone": Color(0.82, 0.78, 0.66),
	},
	{ # 2 矮人国 —— 锻铁、钢、熔炉橙、胡子橙、矿洞黑曜石
		"iron": Color(0.33, 0.27, 0.215), "iron_hi": Color(0.57, 0.47, 0.34), "iron_dk": Color(0.18, 0.135, 0.115),
		"forge": Color(1.0, 0.52, 0.14), "ember": Color(1.0, 0.74, 0.22), "gold": Color(0.77, 0.56, 0.21),
		"leather": Color(0.32, 0.20, 0.115), "beard": Color(0.80, 0.38, 0.085), "beard_hi": Color(0.95, 0.56, 0.16),
		"obsidian": Color(0.135, 0.125, 0.145), "obsidian_hi": Color(0.25, 0.23, 0.27), "crimson": Color(0.52, 0.075, 0.07),
		"dark": Color(0.09, 0.09, 0.115),
	},
	{ # 3 女巫谷 —— 暗紫、毒沼绿、洋红魔光、旧骨白、墨黑
		"purple": Color(0.30, 0.15, 0.47), "purple_hi": Color(0.54, 0.30, 0.72), "purple_dk": Color(0.155, 0.08, 0.25),
		"toxic": Color(0.55, 0.86, 0.26), "toxic_hi": Color(0.77, 0.97, 0.42), "magenta": Color(0.93, 0.36, 0.74),
		"black": Color(0.075, 0.065, 0.11), "pale": Color(0.84, 0.80, 0.86), "hair": Color(0.68, 0.62, 0.80),
		"bone": Color(0.80, 0.75, 0.66), "cyan": Color(0.45, 0.95, 0.92), "dark": Color(0.075, 0.06, 0.10),
		"teal": Color(0.20, 0.42, 0.42), "patch": Color(0.62, 0.50, 0.36),
	},
	{ # 4 魔王城 —— 黑曜石甲、暗红、余烬橙、骨白、暗角
		"dark": Color(0.145, 0.10, 0.115), "plate": Color(0.25, 0.155, 0.175), "plate_hi": Color(0.42, 0.27, 0.285),
		"crimson": Color(0.60, 0.07, 0.07), "crimson_dk": Color(0.30, 0.035, 0.04), "ember": Color(1.0, 0.45, 0.11),
		"glow": Color(1.0, 0.72, 0.22), "bone": Color(0.80, 0.74, 0.62), "horn": Color(0.22, 0.17, 0.16),
		"wine": Color(0.36, 0.06, 0.09), "ash": Color(0.30, 0.26, 0.27),
	},
]


func _p(key: String) -> Color:
	return PALS[_theme].get(key, Color(0.6, 0.6, 0.6))


func build(theme: int, kind: int, opts: Dictionary = {}) -> void:
	_theme = clampi(theme, 0, PALS.size() - 1)
	_kind = kind
	_h = float(opts.get("height", 1.6))
	_elite = bool(opts.get("elite", false))
	_big = bool(opts.get("big_boss", false))
	_dname = String(opts.get("name", ""))
	body = Node3D.new()
	body.name = "Body"
	add_child(body)
	match _kind:
		0: _build_slime()
		1: _build_bat()
		2: _build_mage()
		3: _build_brute()
		4: _build_boss()
	var s: float = _h / _design_h if _design_h > 0.001 else 1.0
	scale = Vector3.ONE * s
	_build_animations()


# ================================================================ 材质 / 基础几何

func _m(col: Color, ink: float = 0.72, shade: float = 0.62) -> ShaderMaterial:
	var key := "%s|%.2f|%.2f" % [col.to_html(false), ink, shade]
	if _cache.has(key):
		return _cache[key]
	var sm := ShaderMaterial.new()
	sm.shader = _shader
	sm.set_shader_parameter("base_color", col)
	sm.set_shader_parameter("tint", Color.WHITE)
	sm.set_shader_parameter("state_color", Color.WHITE)
	sm.set_shader_parameter("glow", 0.0)
	sm.set_shader_parameter("ink", ink)
	sm.set_shader_parameter("shade_floor", shade)
	_cache[key] = sm
	mats.append(sm)
	return sm


func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if nm != "":
		mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _ball(parent: Node3D, pos: Vector3, radii: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, segs: int = 14, nm: String = "", ink: float = 0.70) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = segs
	sm.rings = maxi(segs / 2, 5)
	return _mi(parent, sm, _m(col, ink), pos, rot, radii, nm)


func _box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, nm: String = "", ink: float = 0.68) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(parent, bm, _m(col, ink), pos, rot, Vector3.ONE, nm)


func _cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, col: Color, rot: Vector3 = Vector3.ZERO, segs: int = 12, nm: String = "") -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	return _mi(parent, cm, _m(col), pos, rot, Vector3.ONE, nm)


func _cone(parent: Node3D, base: Vector3, tip: Vector3, r: float, col: Color, segs: int = 8, nm: String = "") -> MeshInstance3D:
	var d: Vector3 = tip - base
	var h: float = maxf(d.length(), 0.001)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	var mi := _mi(parent, cm, _m(col), (base + tip) * 0.5, Vector3.ZERO, Vector3.ONE, nm)
	mi.transform = Transform3D(_basis_y(d.normalized()), (base + tip) * 0.5)
	return mi


func _limb(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, segs: int = 10, cap_a: bool = true, cap_b: bool = true, nm: String = "") -> MeshInstance3D:
	# 锥形圆筒从 a 到 b（a 端半径 r0，b 端半径 r1），可选两端圆头
	var d: Vector3 = b - a
	var h: float = maxf(d.length(), 0.001)
	var cm := CylinderMesh.new()
	cm.top_radius = maxf(r1, 0.004)
	cm.bottom_radius = maxf(r0, 0.004)
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	var mi := _mi(parent, cm, _m(col), (a + b) * 0.5, Vector3.ZERO, Vector3.ONE, nm)
	mi.transform = Transform3D(_basis_y(d.normalized()), (a + b) * 0.5)
	if cap_a:
		_ball(parent, a, Vector3.ONE * r0, col, Vector3.ZERO, maxi(8, segs))
	if cap_b:
		_ball(parent, b, Vector3.ONE * r1, col, Vector3.ZERO, maxi(8, segs))
	return mi


func _torus(parent: Node3D, pos: Vector3, inner: float, outer: float, col: Color, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, nm: String = "") -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = 16
	tm.ring_segments = 8
	return _mi(parent, tm, _m(col), pos, rot, scl, nm)


func _basis_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var x := y.cross(Vector3(0.0, 0.0, 1.0))
	if x.length_squared() < 1e-6:
		x = y.cross(Vector3(1.0, 0.0, 0.0))
	x = x.normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


func _make_mesh(verts: PackedVector3Array, idx: PackedInt32Array) -> ArrayMesh:
	var n := PackedVector3Array()
	n.resize(verts.size())
	for ii in idx.size() / 3:
		var a: int = idx[ii * 3]
		var b: int = idx[ii * 3 + 1]
		var c: int = idx[ii * 3 + 2]
		var fn: Vector3 = (verts[b] - verts[a]).cross(verts[c] - verts[a])
		n[a] += fn
		n[b] += fn
		n[c] += fn
	for i in n.size():
		if n[i].length_squared() > 1e-18:
			n[i] = n[i].normalized()
		else:
			n[i] = Vector3.UP
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## 沿控制点的扁平带脊曲面束（角、树枝、尾巴、发束、布带、触须）
func _lock(parent: Node3D, ctrl: Array, widths_ctrl: Array, col: Color, thick: float = 0.42, ref_center: Variant = null, ref_fixed: Vector3 = Vector3.ZERO, thick_col_alt: int = -1) -> MeshInstance3D:
	var per: int = 3
	var pts: Array = []
	var n: int = ctrl.size()
	for i in n - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, n - 1)]
		for k in per:
			var t: float = float(k) / float(per)
			var t2: float = t * t
			var t3: float = t2 * t
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	pts.append(ctrl[n - 1])
	var ws: Array = []
	for i in n - 1:
		var v1: float = float(widths_ctrl[i])
		var v2: float = float(widths_ctrl[i + 1])
		for k in per:
			ws.append(lerpf(v1, v2, float(k) / float(per)))
	ws.append(float(widths_ctrl[n - 1]))
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var sec: Array = [Vector2(0.50, 0.0), Vector2(0.34, 0.50), Vector2(0.0, 1.0), Vector2(-0.34, 0.50), Vector2(-0.50, 0.0), Vector2(0.0, -0.50)]
	var sc: int = sec.size()
	var mcount: int = pts.size()
	for i in mcount:
		var p: Vector3 = pts[i]
		var t: Vector3 = ((pts[mini(i + 1, mcount - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var ref: Vector3
		if ref_center != null:
			ref = p - (ref_center as Vector3)
		else:
			ref = ref_fixed
		ref = ref - t * ref.dot(t)
		if ref.length_squared() < 1e-8:
			ref = Vector3.UP - t * Vector3.UP.dot(t)
		ref = ref.normalized()
		var wdir: Vector3 = ref.cross(t).normalized()
		var tdir: Vector3 = t.cross(wdir).normalized()
		var w: float = maxf(float(ws[i]), 0.004)
		for sv in sec:
			verts.append(p + wdir * (sv.x * w) + tdir * (sv.y * thick * w))
	for i in mcount - 1:
		for j in sc:
			var j2: int = (j + 1) % sc
			var a0: int = i * sc + j
			var a1: int = i * sc + j2
			var b0: int = (i + 1) * sc + j
			var b1: int = (i + 1) * sc + j2
			idx.append_array([a0, a1, b0, a1, b1, b0])
	var c0i: int = verts.size()
	verts.append(pts[0])
	for j in sc:
		idx.append_array([c0i, (j + 1) % sc, j])
	var c1i: int = verts.size()
	verts.append(pts[mcount - 1])
	var base: int = (mcount - 1) * sc
	for j in sc:
		idx.append_array([c1i, base + j, base + (j + 1) % sc])
	return _mi(parent, _make_mesh(verts, idx), _m(col), Vector3.ZERO, Vector3.ZERO, Vector3.ONE)


## 多边形薄片（翅膀膜 / 披风 / 布片），两侧可见；pts 用局部坐标，fan 三角化
func _fan(parent: Node3D, hub: Vector3, rim: Array, col: Color, nm: String = "") -> MeshInstance3D:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.append(hub)
	for p in rim:
		verts.append(p)
	for i in rim.size() - 1:
		idx.append_array([0, i + 1, i + 2])
	return _mi(parent, _make_mesh(verts, idx), _m(col, 0.66), Vector3.ZERO, Vector3.ZERO, Vector3.ONE, nm)


## 双眼：眼白/发光眼珠 + 竖瞳 + 高光
func _eyes(parent: Node3D, center: Vector3, spacing: float, r: float, glow_col: Color, pupil_col: Color = Color(0.045, 0.035, 0.04), tilt: float = 0.0, z_front: float = 0.0) -> void:
	for sx in [-1.0, 1.0]:
		var ec := Vector3(center.x + sx * spacing * 0.5, center.y, center.z + z_front)
		_ball(parent, ec, Vector3(r, r * 1.08, r * 0.55), glow_col, Vector3(0.0, 0.0, -sx * tilt), 12)
		_ball(parent, ec + Vector3(0.0, 0.0, r * 0.42), Vector3(r * 0.30, r * 0.78, r * 0.24), pupil_col, Vector3(0.0, 0.0, -sx * tilt), 8)
		_ball(parent, ec + Vector3(-sx * r * 0.26, r * 0.32, r * 0.60), Vector3(r * 0.20, r * 0.20, r * 0.10), Color(1.0, 1.0, 0.95), Vector3.ZERO, 6)


func _crown(parent: Node3D, center: Vector3, r: float, h: float, col: Color, spikes: int = 5, tilt_deg: float = 0.0) -> void:
	_torus(parent, center, r - 0.035, r + 0.035, col)
	for i in spikes:
		var a: float = TAU * float(i) / float(spikes)
		var p: Vector3 = center + Vector3(cos(a) * r, 0.0, sin(a) * r)
		var tip: Vector3 = p + Vector3(cos(a) * r * 0.10, h * (1.0 if i % 2 == 0 else 0.72), sin(a) * r * 0.10)
		_cone(parent, p, tip, r * 0.22, col, 6)
	for i in spikes:
		var a2: float = TAU * (float(i) + 0.5) / float(spikes)
		var p2: Vector3 = center + Vector3(cos(a2) * r, 0.0, sin(a2) * r)
		_ball(parent, p2, Vector3.ONE * r * 0.16, col, Vector3.ZERO, 6)


## 一片叶子（扁棱形，沿 dir 伸展）
func _leaf(parent: Node3D, base: Vector3, dir: Vector3, length: float, width: float, col: Color, bend: Vector3 = Vector3.ZERO) -> void:
	var tip: Vector3 = base + dir.normalized() * length + bend
	var mid: Vector3 = base + dir.normalized() * length * 0.5 + bend * 0.35
	_lock(parent, [base, mid, tip], [width * 0.25, width, 0.008], col, 0.22, null, Vector3.UP.cross(dir).normalized() if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT)


# ================================================================ 0. 史莱姆（每层主题）

func _slime_eyes(y: float, z: float, r: float, col: Color, spacing: float = 0.30) -> void:
	_eyes(body, Vector3(0.0, y, z), spacing, r, col, Color(0.05, 0.04, 0.045), 10.0)


func _build_slime() -> void:
	_design_h = 1.02
	var eyes_col: Color = _p("glow")
	match _theme:
		0:
			# 王都 · 城沟泥史莱姆：吞了卫兵头盔与盾牌残片的苔绿泥团
			var base := Color(0.36, 0.50, 0.27)
			var hi := Color(0.54, 0.68, 0.37)
			_blob_slime(Vector3(0, 0.44, 0), Vector3(0.46, 0.43, 0.42), base)
			_blob_slime(Vector3(0, 0.22, 0.0), Vector3(0.52, 0.23, 0.47), base)
			_blob_slime(Vector3(0.05, 0.40, 0.30), Vector3(0.26, 0.22, 0.20), hi)
			# 头顶歪戴的卫兵壶盔 + 红缨 + 铆钉
			_ball(body, Vector3(0.03, 0.83, -0.01), Vector3(0.30, 0.21, 0.29), _p("steel"), Vector3(0, 0, -10.0), 14, "Helmet")
			_torus(body, Vector3(0.03, 0.75, -0.01), 0.26, 0.36, _p("steel_dk"), Vector3(0, 0, -10.0), Vector3(1.0, 1.0, 0.92))
			_box(body, Vector3(0.03, 0.93, 0.0), Vector3(0.055, 0.24, 0.40), _p("steel_hi"), Vector3(0, 0, -10.0))
			# 红缨
			_lock(body, [Vector3(0.08, 1.02, -0.04), Vector3(0.10, 1.07, -0.18), Vector3(0.04, 1.02, -0.30), Vector3(-0.04, 0.94, -0.34)], [0.07, 0.10, 0.08, 0.03], _p("crimson"), 0.55, null, Vector3(0, 1, 0))
			_ball(body, Vector3(0.03, 0.805, 0.275), Vector3(0.035, 0.035, 0.02), _p("gold"), Vector3.ZERO, 8)
			# 侧面的破盾残片
			_torus(body, Vector3(0.44, 0.46, 0.05), 0.12, 0.17, _p("steel_dk"), Vector3(72.0, 20.0, 12.0))
			_ball(body, Vector3(0.47, 0.46, 0.07), Vector3(0.055, 0.055, 0.035), _p("steel"), Vector3(0, 0, 20.0), 10)
			# 泥点 & 水滴
			_ball(body, Vector3(-0.38, 0.62, 0.10), Vector3(0.10, 0.13, 0.10), base, Vector3.ZERO, 10)
			_ball(body, Vector3(-0.46, 0.30, 0.12), Vector3(0.07, 0.12, 0.07), base, Vector3(0, 0, 18.0), 8)
			_ball(body, Vector3(0.44, 0.22, 0.18), Vector3(0.08, 0.10, 0.08), base, Vector3.ZERO, 8)
			_slime_eyes(0.54, 0.36, 0.085, _p("glow"), 0.32)
			# 嘴 + 小尖牙
			_lock(body, [Vector3(-0.14, 0.36, 0.40), Vector3(0.0, 0.33, 0.43), Vector3(0.14, 0.36, 0.40)], [0.05, 0.06, 0.05], Color(0.07, 0.10, 0.07), 0.3, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_cone(body, Vector3(sx * 0.09, 0.355, 0.41), Vector3(sx * 0.09, 0.31, 0.43), 0.032, _p("bone"), 6)
			# 小 BOSS「史莱姆王」：加金冠 + 蓝金王袍披挂
			if _elite or _dname.contains("史莱姆王"):
				_crown(body, Vector3(0.03, 0.98, -0.01), 0.20, 0.20, _p("gold"), 6)
				_ball(body, Vector3(0.03, 1.00, 0.17), Vector3(0.04, 0.05, 0.03), _p("crimson"), Vector3.ZERO, 8)
				_ball(body, Vector3(0.0, 0.42, 0.42), Vector3(0.10, 0.10, 0.03), _p("gold"), Vector3.ZERO, 10)
				_ball(body, Vector3(0.0, 0.42, 0.44), Vector3(0.04, 0.045, 0.025), _p("crimson"), Vector3.ZERO, 8)
		1:
			# 精灵之森 · 树液史莱姆：琥珀色树脂团，嵌着落叶、小枝、蘑菇与嫩芽
			var amber := Color(0.78, 0.46, 0.09)
			_blob_slime(Vector3(0, 0.46, 0), Vector3(0.44, 0.45, 0.42), amber)
			_blob_slime(Vector3(0, 0.22, 0.0), Vector3(0.50, 0.22, 0.46), amber)
			_blob_slime(Vector3(0.02, 0.36, 0.30), Vector3(0.25, 0.26, 0.21), _p("amber_hi"))
			_blob_slime(Vector3(-0.24, 0.62, 0.10), Vector3(0.16, 0.17, 0.15), _p("amber_hi"))
			# 顶部嫩芽
			_limb(body, Vector3(0.0, 0.86, -0.04), Vector3(0.03, 1.02, 0.00), 0.035, 0.025, _p("leaf"))
			_leaf(body, Vector3(0.03, 1.00, 0.0), Vector3(0.7, 0.5, 0.2), 0.34, 0.19, _p("leaf_hi"), Vector3(0.0, 0.03, 0.10))
			_leaf(body, Vector3(0.01, 0.98, 0.0), Vector3(-0.8, 0.4, 0.1), 0.30, 0.17, _p("leaf"), Vector3(0.0, 0.02, 0.09))
			# 身侧嵌入的叶子与小枝
			_leaf(body, Vector3(-0.34, 0.52, 0.22), Vector3(0.35, 0.75, 0.4), 0.26, 0.15, _p("leaf"))
			_leaf(body, Vector3(0.36, 0.28, 0.22), Vector3(-0.2, 0.7, 0.4), 0.24, 0.14, _p("leaf_hi"))
			_limb(body, Vector3(0.30, 0.66, 0.02), Vector3(0.47, 0.80, -0.08), 0.03, 0.018, _p("bark"), 7)
			_limb(body, Vector3(0.38, 0.74, 0.00), Vector3(0.48, 0.70, 0.12), 0.022, 0.012, _p("bark"), 6)
			# 小蘑菇（红伞白柄）+ 小白花
			_limb(body, Vector3(-0.30, 0.68, 0.10), Vector3(-0.32, 0.78, 0.10), 0.035, 0.028, _p("bone"), 8)
			_ball(body, Vector3(-0.32, 0.80, 0.10), Vector3(0.10, 0.055, 0.10), _p("crimson"), Vector3.ZERO, 10)
			for bp in [Vector3(-0.36, 0.845, 0.14), Vector3(-0.29, 0.85, 0.06), Vector3(-0.25, 0.84, 0.12)]:
				_ball(body, bp, Vector3.ONE * 0.017, Color(0.96, 0.93, 0.86), Vector3.ZERO, 6)
			for i in 5:
				var a: float = TAU * float(i) / 5.0
				_ball(body, Vector3(0.26 + cos(a) * 0.045, 0.66, 0.33 + sin(a) * 0.03), Vector3.ONE * 0.035, _p("flower"), Vector3.ZERO, 6)
			_ball(body, Vector3(0.26, 0.665, 0.34), Vector3.ONE * 0.028, _p("amber_hi"), Vector3.ZERO, 6)
			# 半透明感的亮泡
			for bp2 in [Vector3(-0.16, 0.72, 0.14), Vector3(0.12, 0.80, 0.20), Vector3(0.34, 0.56, 0.26), Vector3(-0.38, 0.36, 0.26)]:
				_ball(body, bp2, Vector3.ONE * 0.045, _p("amber_hi"), Vector3.ZERO, 8)
			_slime_eyes(0.54, 0.36, 0.082, _p("glow"), 0.30)
			_lock(body, [Vector3(-0.10, 0.365, 0.40), Vector3(0.0, 0.345, 0.425), Vector3(0.10, 0.365, 0.40)], [0.042, 0.05, 0.042], Color(0.25, 0.13, 0.03), 0.3, null, Vector3(0, 0, 1))
		2:
			# 矮人国 · 熔渣史莱姆：黑曜石矿渣团 + 熔岩裂缝 + 铆铁箍 + 炉口火芯
			var obs := _p("obsidian")
			_blob_slime(Vector3(0, 0.42, 0), Vector3(0.45, 0.40, 0.42), obs)
			_blob_slime(Vector3(0, 0.20, 0.0), Vector3(0.52, 0.21, 0.47), obs)
			# 头顶破口里的熔核
			_ball(body, Vector3(0.0, 0.80, 0.0), Vector3(0.23, 0.10, 0.22), _p("forge"), Vector3.ZERO, 12)
			_ball(body, Vector3(0.0, 0.81, 0.0), Vector3(0.14, 0.07, 0.14), _p("ember"), Vector3.ZERO, 10)
			_cone(body, Vector3(0.0, 0.84, 0.0), Vector3(0.03, 1.08, -0.02), 0.075, _p("ember"), 7)
			_cone(body, Vector3(-0.10, 0.83, 0.02), Vector3(-0.16, 0.99, 0.0), 0.045, _p("forge"), 6)
			_cone(body, Vector3(0.10, 0.83, 0.02), Vector3(0.15, 0.97, 0.0), 0.04, _p("forge"), 6)
			# 锯齿黑曜石碎块
			for sp in [[Vector3(-0.34, 0.62, 0.05), Vector3(-0.48, 0.82, -0.05), 0.11], [Vector3(0.34, 0.58, 0.05), Vector3(0.50, 0.74, 0.0), 0.10], [Vector3(0.24, 0.76, -0.10), Vector3(0.34, 0.95, -0.18), 0.085], [Vector3(-0.28, 0.40, -0.20), Vector3(-0.44, 0.48, -0.28), 0.09]]:
				_cone(body, sp[0], sp[1], sp[2], _p("obsidian_hi"), 6)
			# 熔岩裂缝（亮橙条）
			_lock(body, [Vector3(-0.12, 0.76, 0.20), Vector3(-0.06, 0.60, 0.42), Vector3(0.10, 0.47, 0.47), Vector3(0.05, 0.30, 0.47)], [0.06, 0.085, 0.07, 0.03], _p("forge"), 0.25, null, Vector3(0, 0, 1))
			_lock(body, [Vector3(0.36, 0.56, 0.24), Vector3(0.45, 0.42, 0.26), Vector3(0.42, 0.27, 0.27)], [0.05, 0.065, 0.03], _p("ember"), 0.25, null, Vector3(0.6, 0, 0.8))
			_lock(body, [Vector3(-0.38, 0.50, 0.14), Vector3(-0.46, 0.36, 0.16), Vector3(-0.41, 0.22, 0.16)], [0.045, 0.06, 0.028], _p("ember"), 0.25, null, Vector3(-0.7, 0, 0.7))
			# 铆铁腰箍 + 铆钉
			_torus(body, Vector3(0.0, 0.48, 0.0), 0.42, 0.505, _p("iron"), Vector3.ZERO, Vector3(1.0, 1.0, 0.92))
			for i in 8:
				var a2: float = TAU * float(i) / 8.0
				_ball(body, Vector3(cos(a2) * 0.47, 0.48, sin(a2) * 0.44), Vector3.ONE * 0.032, _p("iron_hi"), Vector3.ZERO, 6)
			_slime_eyes(0.55, 0.36, 0.075, _p("ember"), 0.30)
			_lock(body, [Vector3(-0.12, 0.36, 0.405), Vector3(0.0, 0.33, 0.43), Vector3(0.12, 0.36, 0.405)], [0.045, 0.055, 0.045], _p("forge"), 0.3, null, Vector3(0, 0, 1))
		3:
			# 女巫谷 · 毒雾史莱姆：紫沼毒泥 + 歪戴小尖帽 + 毒泡与蘑菇
			var pur := Color(0.40, 0.18, 0.54)
			var pur_hi := Color(0.63, 0.36, 0.78)
			_blob_slime(Vector3(0, 0.44, 0), Vector3(0.45, 0.43, 0.42), pur)
			_blob_slime(Vector3(0, 0.22, 0.0), Vector3(0.51, 0.22, 0.46), pur)
			_blob_slime(Vector3(0.02, 0.38, 0.30), Vector3(0.25, 0.24, 0.21), pur_hi)
			# 小女巫尖帽（宽帽檐 + 弯折帽尖 + 紫带金扣）
			_cyl(body, Vector3(0.03, 0.89, -0.03), 0.30, 0.34, 0.045, _p("black"), Vector3(6.0, 0, -8.0), 16)
			_torus(body, Vector3(0.03, 0.89, -0.03), 0.28, 0.35, _p("black"), Vector3(6.0, 0, -8.0))
			_cone(body, Vector3(0.03, 0.90, -0.03), Vector3(0.02, 1.20, -0.04), 0.20, _p("black"), 10)
			_torus(body, Vector3(0.03, 0.935, -0.03), 0.12, 0.20, _p("purple_hi"), Vector3(6.0, 0, -8.0))
			_box(body, Vector3(0.03, 0.945, 0.155), Vector3(0.07, 0.075, 0.025), _p("gold"), Vector3(6.0, 0, -8.0))
			# 弯折的帽尖（第二段倒向一侧）
			_limb(body, Vector3(0.02, 1.19, -0.04), Vector3(0.14, 1.24, -0.08), 0.075, 0.045, _p("black"), 8, false, false)
			_limb(body, Vector3(0.14, 1.24, -0.08), Vector3(0.26, 1.18, -0.10), 0.045, 0.012, _p("black"), 8, false, true)
			# 毒泡 / 蘑菇
			for bp in [Vector3(-0.30, 0.70, 0.12), Vector3(0.34, 0.66, 0.20), Vector3(-0.40, 0.42, 0.22), Vector3(0.24, 0.80, 0.08)]:
				_ball(body, bp, Vector3.ONE * 0.06, _p("toxic"), Vector3.ZERO, 8)
				_ball(body, bp + Vector3(-0.015, 0.02, 0.03), Vector3.ONE * 0.02, _p("toxic_hi"), Vector3.ZERO, 6)
			_limb(body, Vector3(-0.34, 0.64, 0.20), Vector3(-0.35, 0.76, 0.22), 0.028, 0.022, _p("pale"), 7)
			_ball(body, Vector3(-0.35, 0.775, 0.22), Vector3(0.085, 0.05, 0.085), _p("magenta"), Vector3.ZERO, 10)
			_slime_eyes(0.54, 0.36, 0.085, _p("toxic_hi"), 0.31)
			_lock(body, [Vector3(-0.10, 0.36, 0.40), Vector3(0.0, 0.335, 0.43), Vector3(0.10, 0.36, 0.40)], [0.04, 0.055, 0.04], Color(0.12, 0.05, 0.16), 0.3, null, Vector3(0, 0, 1))
		4:
			# 魔王城 · 烬火魔史莱姆：焦黑赤红熔泥 + 双角 + 余烬裂纹 + 小蝠翼 + 獠牙
			var dr := _p("crimson_dk")
			_blob_slime(Vector3(0, 0.42, 0), Vector3(0.45, 0.41, 0.42), dr)
			_blob_slime(Vector3(0, 0.21, 0.0), Vector3(0.52, 0.22, 0.47), dr)
			_blob_slime(Vector3(0.02, 0.38, 0.30), Vector3(0.25, 0.24, 0.21), _p("crimson"))
			# 双角
			_lock(body, [Vector3(-0.22, 0.72, 0.02), Vector3(-0.36, 0.86, 0.04), Vector3(-0.42, 1.04, 0.08), Vector3(-0.34, 1.16, 0.13)], [0.13, 0.11, 0.07, 0.02], _p("horn"), 0.7, null, Vector3(0, 0, 1))
			_lock(body, [Vector3(0.22, 0.72, 0.02), Vector3(0.36, 0.86, 0.04), Vector3(0.42, 1.04, 0.08), Vector3(0.34, 1.16, 0.13)], [0.13, 0.11, 0.07, 0.02], _p("horn"), 0.7, null, Vector3(0, 0, 1))
			# 顶部余烬火焰
			_cone(body, Vector3(0.0, 0.80, 0.0), Vector3(0.02, 1.06, -0.02), 0.12, _p("ember"), 7)
			_cone(body, Vector3(-0.08, 0.80, 0.02), Vector3(-0.12, 0.96, 0.0), 0.065, _p("glow"), 6)
			_cone(body, Vector3(0.08, 0.80, 0.02), Vector3(0.12, 0.95, 0.0), 0.06, _p("glow"), 6)
			# 小蝠翼
			for sx in [-1.0, 1.0]:
				var hub: Vector3 = Vector3(sx * 0.34, 0.54, -0.14)
				var rim: Array = []
				for d2 in [[0.28, 0.22, -0.04], [0.54, 0.20, -0.10], [0.60, 0.00, -0.12], [0.44, -0.10, -0.08], [0.36, -0.24, -0.04], [0.20, -0.12, -0.02]]:
					rim.append(hub + Vector3(sx * float(d2[0]), float(d2[1]), float(d2[2])))
				_fan(body, hub, rim, _p("wine"))
				_limb(body, hub, rim[1], 0.035, 0.018, _p("horn"), 6)
			# 熔岩裂纹
			_lock(body, [Vector3(-0.12, 0.76, 0.17), Vector3(-0.06, 0.60, 0.37), Vector3(0.08, 0.47, 0.425), Vector3(0.02, 0.30, 0.465)], [0.05, 0.07, 0.055, 0.025], _p("ember"), 0.25, null, Vector3(0, 0, 1))
			_lock(body, [Vector3(0.35, 0.52, 0.22), Vector3(0.43, 0.39, 0.19), Vector3(0.39, 0.24, 0.24)], [0.04, 0.055, 0.025], _p("glow"), 0.25, null, Vector3(0.6, 0, 0.8))
			_slime_eyes(0.55, 0.36, 0.082, _p("glow"), 0.31)
			# 咧开的锯齿嘴
			_lock(body, [Vector3(-0.17, 0.37, 0.41), Vector3(0.0, 0.32, 0.445), Vector3(0.17, 0.37, 0.41)], [0.05, 0.07, 0.05], Color(0.06, 0.02, 0.025), 0.3, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_cone(body, Vector3(sx * 0.10, 0.375, 0.415), Vector3(sx * 0.10, 0.315, 0.44), 0.04, _p("bone"), 6)
				_cone(body, Vector3(sx * 0.045, 0.345, 0.44), Vector3(sx * 0.045, 0.39, 0.425), 0.028, _p("bone"), 6)


func _blob_slime(pos: Vector3, radii: Vector3, col: Color) -> void:
	_ball(body, pos, radii, col, Vector3.ZERO, 18, "", 0.62)
	# 高光小泡（赛璐璐史莱姆的亮面水滴）
	_ball(body, pos + Vector3(-radii.x * 0.42, radii.y * 0.46, radii.z * 0.62), Vector3(radii.x * 0.20, radii.y * 0.16, 0.05), col.lightened(0.42), Vector3.ZERO, 8)


# ================================================================ 1. 蝠类（每层主题）

func _make_wing(sx: float, shoulder: Vector3, rim_pts: Array, membrane_col: Color, bone_col: Color, hub_extra: Array = [], cell: float = 0.058) -> Node3D:
	var w := Node3D.new()
	w.name = "WingL" if sx > 0.0 else "WingR"
	w.position = shoulder
	body.add_child(w)
	_wings_extra(w, sx, rim_pts, membrane_col, bone_col, hub_extra, cell)
	_wing_nodes.append(w)
	return w


func _wings_extra(w: Node3D, sx: float, rim_pts: Array, membrane_col: Color, bone_col: Color, hub_extra: Array, cell: float) -> void:
	var hub := Vector3.ZERO
	var rim: Array = []
	for d in rim_pts:
		rim.append(Vector3(sx * float(d[0]), float(d[1]), float(d[2])))
	_fan(w, hub, rim, membrane_col, "WingMembrane")
	# 翼骨（前缘粗骨 + 指骨）
	var arm_pts: Array = [hub, rim[0], rim[1], rim[2]]
	for i in arm_pts.size() - 1:
		_limb(w, arm_pts[i], arm_pts[i + 1], cell, cell * 0.72, bone_col, 7)
	# 从腕部向膜缘拉几根细骨
	for idx in [3, 4, 5, 6]:
		if idx < rim.size():
			_limb(w, rim[1], rim[idx], cell * 0.52, cell * 0.22, bone_col, 6, false, false)
	# 翼爪
	_cone(w, rim[1], rim[1] + Vector3(sx * cell * 0.6, cell * 1.5, 0.0), cell * 0.62, bone_col, 6)


func _build_bat() -> void:
	_design_h = 1.02
	var eyes_col: Color = _p("glow")
	match _theme:
		0:
			# 王都 · 钟楼石像鬼蝠：石灰色石像鬼，苔藓斑 + 石翼 + 小角
			var stone := Color(0.48, 0.51, 0.56)
			var stone_dk := Color(0.31, 0.33, 0.39)
			_ball(body, Vector3(0, 0.64, 0.0), Vector3(0.20, 0.24, 0.19), stone, Vector3.ZERO, 14)
			_ball(body, Vector3(0, 0.82, 0.09), Vector3(0.17, 0.15, 0.16), stone, Vector3.ZERO, 14)
			# 大耳 + 角
			for sx in [-1.0, 1.0]:
				_cone(body, Vector3(sx * 0.11, 0.92, 0.04), Vector3(sx * 0.17, 1.10, 0.0), 0.065, stone_dk, 7)
				_cone(body, Vector3(sx * 0.08, 0.93, 0.10), Vector3(sx * 0.10, 1.02, 0.13), 0.035, stone, 6)
				# 苔藓斑
				_ball(body, Vector3(sx * 0.12, 0.78, -0.02), Vector3(0.06, 0.045, 0.06), _p("moss"), Vector3.ZERO, 8)
				_ball(body, Vector3(sx * 0.14, 0.40, 0.04), Vector3(0.045, 0.035, 0.045), _p("moss"), Vector3.ZERO, 8)
			_ball(body, Vector3(0.02, 0.80, 0.24), Vector3(0.05, 0.055, 0.07), stone_dk, Vector3.ZERO, 8)
			_make_wing(1.0, Vector3(0.15, 0.70, 0.02), [[0.14, 0.10, 0.0], [0.42, 0.20, 0.0], [0.74, 0.16, 0.0], [0.64, -0.02, 0.0], [0.56, -0.22, 0.0], [0.46, -0.34, 0.0], [0.34, -0.20, 0.0], [0.24, -0.28, 0.0], [0.10, -0.10, 0.0]], stone, stone_dk)
			_make_wing(-1.0, Vector3(-0.15, 0.70, 0.02), [[0.14, 0.10, 0.0], [0.42, 0.20, 0.0], [0.74, 0.16, 0.0], [0.64, -0.02, 0.0], [0.56, -0.22, 0.0], [0.46, -0.34, 0.0], [0.34, -0.20, 0.0], [0.24, -0.28, 0.0], [0.10, -0.10, 0.0]], stone, stone_dk)
			# 石纹暗缝 + 尾巴
			_lock(body, [Vector3(-0.08, 0.72, 0.185), Vector3(0.02, 0.66, 0.205), Vector3(0.09, 0.55, 0.17)], [0.025, 0.02, 0.012], stone_dk, 0.25, null, Vector3(0, 0, 1))
			_lock(body, [Vector3(0, 0.46, -0.12), Vector3(0.05, 0.34, -0.24), Vector3(0.02, 0.24, -0.32)], [0.055, 0.04, 0.015], stone_dk, 0.5, null, Vector3(0, 0, 1))
			_eyes(body, Vector3(0.0, 0.84, 0.175), 0.15, 0.058, _p("glow"), Color(0.12, 0.06, 0.04), 14.0)
			_cone(body, Vector3(-0.05, 0.75, 0.21), Vector3(-0.05, 0.70, 0.235), 0.026, _p("bone"), 5)
			_cone(body, Vector3(0.05, 0.75, 0.21), Vector3(0.05, 0.70, 0.235), 0.026, _p("bone"), 5)
		1:
			# 精灵之森 · 森灵毒蛾：绒毛身体、嫩绿/奶白蛾翼、羽状触角、翅眼斑
			var fuzz := Color(0.80, 0.72, 0.50)
			var wing_c := Color(0.36, 0.60, 0.26)
			var wing_hi := Color(0.80, 0.86, 0.52)
			_ball(body, Vector3(0, 0.62, 0.0), Vector3(0.17, 0.26, 0.16), fuzz, Vector3.ZERO, 14)
			_ball(body, Vector3(0, 0.84, 0.08), Vector3(0.14, 0.13, 0.14), fuzz, Vector3.ZERO, 14)
			for bstrip in range(3):
				_torus(body, Vector3(0, 0.48 + 0.13 * float(bstrip), 0.0), 0.13, 0.185, Color(0.58, 0.46, 0.28) if bstrip % 2 == 0 else fuzz, Vector3.ZERO, Vector3(1.0, 1.0, 0.95))
			for sx in [-1.0, 1.0]:
				# 羽状触角（主干 + 小羽枝）
				_limb(body, Vector3(sx * 0.06, 0.95, 0.10), Vector3(sx * 0.22, 1.16, 0.16), 0.028, 0.012, _p("bark"), 6)
				for k in 4:
					var t: float = 0.25 + 0.2 * float(k)
					var bp: Vector3 = Vector3(sx * (0.06 + 0.16 * t), 0.95 + 0.21 * t, 0.10 + 0.06 * t)
					_cone(body, bp, bp + Vector3(sx * 0.08, 0.05, 0.02), 0.034, wing_hi, 5)
					_cone(body, bp, bp + Vector3(-sx * 0.02, 0.09, 0.04), 0.032, fuzz, 5)
			for sx in [-1.0, 1.0]:
				var w := _make_wing(sx, Vector3(0.10, 0.72, 0.0), [[0.10, 0.08, 0.0], [0.34, 0.26, 0.0], [0.62, 0.28, 0.0], [0.80, 0.10, 0.0], [0.72, -0.10, 0.0], [0.58, -0.28, 0.0], [0.42, -0.34, 0.0], [0.28, -0.22, 0.0], [0.12, -0.10, 0.0]], wing_c, wing_hi, [], 0.06)
				# 下翅（小一点的后翅）
				_fan(w, Vector3(sx * 0.02, 0.60, 0.03), [Vector3(sx * 0.16, 0.66, 0.04), Vector3(sx * 0.46, 0.54, 0.04), Vector3(sx * 0.66, 0.30, 0.03), Vector3(sx * 0.56, 0.04, 0.02), Vector3(sx * 0.36, -0.14, 0.02), Vector3(sx * 0.16, -0.04, 0.02)], Color(0.52, 0.73, 0.36))
				# 翅眼斑
				_ball(w, Vector3(sx * 0.48, 0.50, 0.05), Vector3(0.11, 0.12, 0.022), _p("glow"), Vector3.ZERO, 10)
				_ball(w, Vector3(sx * 0.49, 0.50, 0.065), Vector3(0.055, 0.06, 0.02), _p("purple"), Vector3.ZERO, 8)
				_ball(w, Vector3(sx * 0.50, 0.50, 0.075), Vector3(0.022, 0.025, 0.016), Color(0.96, 0.96, 0.80), Vector3.ZERO, 6)
				_ball(w, Vector3(sx * 0.66, 0.18, 0.04), Vector3(0.045, 0.05, 0.018), _p("glow"), Vector3.ZERO, 8)
			_eyes(body, Vector3(0.0, 0.86, 0.175), 0.125, 0.060, _p("glow"), Color(0.08, 0.10, 0.05), 8.0)
			# 口器 / 小触须 + 尾端绒毛
			_lock(body, [Vector3(0, 0.47, -0.10), Vector3(0.03, 0.34, -0.20), Vector3(0.0, 0.24, -0.27)], [0.09, 0.07, 0.03], Color(0.62, 0.52, 0.32), 0.5, null, Vector3(0, 0, 1))
		2:
			# 矮人国 · 矿洞火蝠：煤黑绒毛 + 余烬翼膜 + 矿工小盔（烛火）+ 火尾
			var soot := Color(0.16, 0.155, 0.18)
			var mem := Color(0.30, 0.17, 0.14)
			var mem_hi := _p("forge")
			_ball(body, Vector3(0, 0.64, 0.0), Vector3(0.20, 0.24, 0.19), soot, Vector3.ZERO, 14)
			_ball(body, Vector3(0, 0.83, 0.09), Vector3(0.17, 0.15, 0.16), soot, Vector3.ZERO, 14)
			for sx in [-1.0, 1.0]:
				_cone(body, Vector3(sx * 0.12, 0.93, 0.03), Vector3(sx * 0.21, 1.11, -0.01), 0.07, soot, 7)
				_cone(body, Vector3(sx * 0.145, 0.97, 0.045), Vector3(sx * 0.19, 1.06, 0.04), 0.035, Color(0.52, 0.30, 0.22), 6)
			# 矿工小盔（半球 + 帽檐 + 烛火）
			_ball(body, Vector3(0.0, 0.955, 0.09), Vector3(0.135, 0.085, 0.135), _p("iron_hi"), Vector3.ZERO, 12)
			_cyl(body, Vector3(0.0, 0.925, 0.10), 0.17, 0.18, 0.03, _p("iron"), Vector3(0.0, 0.0, 0.0), 14)
			_cyl(body, Vector3(0.0, 0.955, 0.21), 0.028, 0.028, 0.05, _p("iron_dk"), Vector3.ZERO, 8)
			_cone(body, Vector3(0.0, 0.98, 0.21), Vector3(0.0, 1.09, 0.21), 0.045, _p("ember"), 6)
			_cone(body, Vector3(0.0, 0.985, 0.21), Vector3(0.0, 1.05, 0.21), 0.026, Color(1.0, 0.9, 0.5), 6)
			for sx in [-1.0, 1.0]:
				var w := _make_wing(sx, Vector3(0.15, 0.70, 0.02), [[0.14, 0.10, 0.0], [0.42, 0.20, 0.0], [0.74, 0.14, 0.0], [0.64, -0.02, 0.0], [0.56, -0.22, 0.0], [0.46, -0.34, 0.0], [0.34, -0.20, 0.0], [0.24, -0.28, 0.0], [0.10, -0.10, 0.0]], mem, soot)
				# 翼膜上的熔光斑
				_ball(w, Vector3(sx * 0.36, -0.04, 0.025), Vector3(0.12, 0.10, 0.018), mem_hi, Vector3.ZERO, 8)
				_ball(w, Vector3(sx * 0.24, 0.10, 0.025), Vector3(0.055, 0.05, 0.016), _p("ember"), Vector3.ZERO, 6)
			# 火尾
			_lock(body, [Vector3(0, 0.48, -0.13), Vector3(0.04, 0.36, -0.25), Vector3(0.0, 0.27, -0.33)], [0.055, 0.04, 0.022], soot, 0.55, null, Vector3(0, 0, 1))
			_ball(body, Vector3(0.0, 0.255, -0.34), Vector3(0.065, 0.085, 0.065), _p("ember"), Vector3.ZERO, 8)
			_cone(body, Vector3(0.0, 0.26, -0.34), Vector3(0.0, 0.40, -0.37), 0.05, _p("forge"), 6)
			_eyes(body, Vector3(0.0, 0.84, 0.175), 0.15, 0.058, _p("ember"), Color(0.09, 0.03, 0.02), 12.0)
			_cone(body, Vector3(-0.045, 0.755, 0.21), Vector3(-0.045, 0.705, 0.235), 0.024, _p("bone"), 5)
			_cone(body, Vector3(0.045, 0.755, 0.21), Vector3(0.045, 0.705, 0.235), 0.024, _p("bone"), 5)
		3:
			# 女巫谷 · 夜魇蝠：暗紫绒翼 + 翅上弦月纹 + 长耳 + 青蓝魔眼
			var nb := Color(0.22, 0.14, 0.34)
			var nb_hi := Color(0.34, 0.22, 0.50)
			_ball(body, Vector3(0, 0.64, 0.0), Vector3(0.19, 0.24, 0.18), nb, Vector3.ZERO, 14)
			_ball(body, Vector3(0, 0.82, 0.09), Vector3(0.16, 0.145, 0.155), nb, Vector3.ZERO, 14)
			for sx in [-1.0, 1.0]:
				# 长耳（带内耳紫）
				_cone(body, Vector3(sx * 0.10, 0.92, 0.03), Vector3(sx * 0.17, 1.16, -0.02), 0.068, nb, 7)
				_cone(body, Vector3(sx * 0.115, 0.95, 0.055), Vector3(sx * 0.16, 1.10, 0.015), 0.035, _p("purple_hi"), 6)
				var w := _make_wing(sx, Vector3(0.15, 0.70, 0.02), [[0.14, 0.10, 0.0], [0.42, 0.22, 0.0], [0.76, 0.16, 0.0], [0.69, 0.02, 0.0], [0.62, -0.12, 0.0], [0.54, -0.26, 0.0], [0.48, -0.40, 0.0], [0.34, -0.22, 0.0], [0.22, -0.30, 0.0], [0.10, -0.10, 0.0]], nb, Color(0.17, 0.10, 0.27))
				# 弦月纹（大圆弧 + 同色小圆覆盖出月牙感：用亮色球 + 背景色球偏移）
				_ball(w, Vector3(sx * 0.46, 0.06, 0.022), Vector3(0.105, 0.115, 0.016), Color(0.93, 0.86, 0.55), Vector3(0, 0, 24.0 * sx), 12)
				_ball(w, Vector3(sx * 0.495, 0.085, 0.030), Vector3(0.090, 0.100, 0.014), nb_hi, Vector3(0, 0, 24.0 * sx), 12)
				# 小星点
				for sp in [Vector3(sx * 0.28, -0.10, 0.02), Vector3(sx * 0.56, 0.18, 0.02)]:
					_ball(w, sp, Vector3(0.028, 0.028, 0.014), Color(0.93, 0.86, 0.55), Vector3.ZERO, 6)
			_lock(body, [Vector3(0, 0.48, -0.12), Vector3(0.05, 0.35, -0.24), Vector3(0.0, 0.25, -0.31)], [0.055, 0.04, 0.016], nb, 0.5, null, Vector3(0, 0, 1))
			_eyes(body, Vector3(0.0, 0.84, 0.17), 0.145, 0.060, _p("cyan"), Color(0.05, 0.04, 0.10), 14.0)
			_cone(body, Vector3(-0.04, 0.75, 0.205), Vector3(-0.04, 0.705, 0.23), 0.022, _p("pale"), 5)
			_cone(body, Vector3(0.04, 0.75, 0.205), Vector3(0.04, 0.705, 0.23), 0.022, _p("pale"), 5)
		4:
			# 魔王城 · 炼狱魔蝠：赤黑魔身、大弯角、带刺翼肘、余烬尾焰
			var db := _p("crimson_dk")
			var db_hi := _p("crimson")
			_ball(body, Vector3(0, 0.64, 0.0), Vector3(0.21, 0.25, 0.20), db, Vector3.ZERO, 14)
			_ball(body, Vector3(0, 0.83, 0.09), Vector3(0.18, 0.155, 0.17), db_hi, Vector3.ZERO, 14)
			# 大弯角（从额头两侧向后上弯）
			_lock(body, [Vector3(-0.11, 0.93, 0.08), Vector3(-0.22, 1.04, 0.04), Vector3(-0.27, 1.18, -0.04), Vector3(-0.20, 1.28, -0.10)], [0.105, 0.09, 0.06, 0.015], _p("horn"), 0.75, null, Vector3(0, 0, 1))
			_lock(body, [Vector3(0.11, 0.93, 0.08), Vector3(0.22, 1.04, 0.04), Vector3(0.27, 1.18, -0.04), Vector3(0.20, 1.28, -0.10)], [0.105, 0.09, 0.06, 0.015], _p("horn"), 0.75, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				var w := _make_wing(sx, Vector3(0.16, 0.70, 0.02), [[0.15, 0.14, 0.0], [0.44, 0.24, 0.0], [0.80, 0.18, 0.0], [0.70, 0.02, 0.0], [0.62, -0.14, 0.0], [0.52, -0.30, 0.0], [0.42, -0.20, 0.0], [0.32, -0.32, 0.0], [0.10, -0.10, 0.0]], _p("wine"), _p("horn"))
				# 翼肘骨刺 + 翼膜余烬边
				_cone(w, Vector3(sx * 0.44, 0.24, 0.0), Vector3(sx * 0.48, 0.42, 0.0), 0.05, _p("bone"), 6)
				_ball(w, Vector3(sx * 0.50, -0.10, 0.02), Vector3(0.10, 0.08, 0.016), _p("ember"), Vector3.ZERO, 8)
			# 余烬尾
			_lock(body, [Vector3(0, 0.48, -0.13), Vector3(0.04, 0.36, -0.26), Vector3(0.0, 0.26, -0.34)], [0.06, 0.045, 0.025], db, 0.55, null, Vector3(0, 0, 1))
			_cone(body, Vector3(0.0, 0.24, -0.34), Vector3(0.0, 0.42, -0.37), 0.07, _p("ember"), 7)
			_cone(body, Vector3(0.0, 0.25, -0.34), Vector3(0.0, 0.35, -0.36), 0.04, _p("glow"), 6)
			_eyes(body, Vector3(0.0, 0.85, 0.185), 0.16, 0.062, _p("glow"), Color(0.08, 0.025, 0.02), 16.0)
			# 獠牙 + 咧口
			_lock(body, [Vector3(-0.09, 0.77, 0.205), Vector3(0.0, 0.745, 0.225), Vector3(0.09, 0.77, 0.205)], [0.035, 0.045, 0.035], Color(0.08, 0.025, 0.025), 0.3, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_cone(body, Vector3(sx * 0.055, 0.765, 0.215), Vector3(sx * 0.055, 0.71, 0.24), 0.028, _p("bone"), 5)
				_cone(body, Vector3(sx * 0.025, 0.75, 0.228), Vector3(sx * 0.025, 0.785, 0.218), 0.02, _p("bone"), 5)


# ================================================================ 2. 法师类（每层主题）

func _robe_cone(top_y: float, hem_y: float, top_r: float, hem_r: float, col: Color, hem_col: Color, fold_col: Color, folds: int = 7, segs: int = 18) -> void:
	_cyl(body, Vector3(0.0, (top_y + hem_y) * 0.5, 0.0), top_r, hem_r, top_y - hem_y, col, Vector3.ZERO, segs)
	_ball(body, Vector3(0.0, hem_y + 0.015, 0.0), Vector3(hem_r * 0.96, 0.055, hem_r * 0.88), hem_col, Vector3.ZERO, 16)
	_torus(body, Vector3(0.0, hem_y + 0.07, 0.0), hem_r * 0.78, hem_r * 1.0, hem_col, Vector3.ZERO, Vector3(1.0, 1.0, 0.88))
	# 竖向褶皱条（正面 + 背面）
	for i in folds:
		var a: float = lerpf(-1.15, 1.15, float(i) / float(maxi(folds - 1, 1)))
		var s: float = sin(a)
		var c: float = cos(a)
		var r0: float = top_r
		var r1: float = hem_r * 1.005
		_lock(body, [Vector3(s * r0, top_y - 0.04, c * r0), Vector3(s * lerpf(r0, r1, 0.5), lerpf(top_y, hem_y, 0.5), c * lerpf(r0, r1, 0.5)), Vector3(s * r1, hem_y + 0.04, c * r1)], [0.05, 0.085, 0.11], fold_col if i % 2 == 0 else col.lightened(0.10), 0.26, null, Vector3(s, 0.0, c))
	# 下摆破布尖角
	for i in 5:
		var a2: float = -0.9 + 0.45 * float(i)
		var p: Vector3 = Vector3(sin(a2) * hem_r * 0.93, hem_y + 0.05, cos(a2) * hem_r * 0.90)
		_cone(body, p, p + Vector3(sin(a2) * 0.06, -0.16 - 0.04 * float(i % 2), cos(a2) * 0.05), 0.075, hem_col, 6)


func _mage_arm(sx: float, sleeve_col: Color, cuff_col: Color, hand_col: Color, shoulder_y: float = 1.48) -> Node3D:
	var arm := Node3D.new()
	arm.name = "ArmL" if sx > 0.0 else "ArmR"
	arm.position = Vector3(sx * 0.30, shoulder_y, 0.02)
	body.add_child(arm)
	_arm_nodes.append(arm)
	# 上臂 → 宽大垂袖（喇叭袖口）
	_limb(arm, Vector3(0.0, 0.0, 0.0), Vector3(sx * 0.13, -0.20, 0.08), 0.155, 0.145, sleeve_col, 11)
	_limb(arm, Vector3(sx * 0.12, -0.17, 0.07), Vector3(sx * 0.235, -0.36, 0.21), 0.155, 0.19, sleeve_col, 12, false, false)
	_torus(arm, Vector3(sx * 0.235, -0.36, 0.21), 0.17, 0.215, cuff_col, Vector3(52.0, sx * -34.0, 0.0))
	_ball(arm, Vector3(sx * 0.255, -0.405, 0.235), Vector3(0.082, 0.072, 0.082), hand_col, Vector3.ZERO, 12)
	return arm


func _staff(parent: Node3D, local_pos: Vector3, bottom: float, top: float, wood_col: Color, handle_r: float = 0.045, knots: bool = true) -> Node3D:
	var st := Node3D.new()
	st.name = "Staff"
	st.position = local_pos
	parent.add_child(st)
	_limb(st, Vector3(0.0, bottom, 0.0), Vector3(0.0, top, 0.0), handle_r * 0.85, handle_r, wood_col, 9, true, false)
	if knots:
		for ky in [bottom * 0.5, -0.05, top * 0.55]:
			_torus(st, Vector3(0.0, ky, 0.0), handle_r * 0.82, handle_r * 1.35, wood_col.darkened(0.12), Vector3(0.0, 0.0, 8.0))
	return st


func _build_mage() -> void:
	match _theme:
		0:
			# 王都 · 宫廷叛逃法师：王室蓝金长袍 + 宽檐尖帽 + 白须 + 金月蓝晶法杖
			_design_h = 2.50
			var blue := _p("cloth")
			var blue_hi := _p("cloth_hi")
			_robe_cone(1.46, 0.06, 0.30, 0.62, blue, _p("gold"), blue_hi, 7)
			# 正面金色纹章门襟 + 星点
			_lock(body, [Vector3(0.0, 1.42, 0.30), Vector3(0.0, 1.10, 0.40), Vector3(0.0, 0.62, 0.55), Vector3(0.0, 0.16, 0.63)], [0.075, 0.085, 0.10, 0.075], _p("gold"), 0.22, null, Vector3(0, 0, 1))
			for sp in [Vector3(-0.24, 0.78, 0.50), Vector3(0.28, 0.55, 0.51), Vector3(-0.33, 0.37, 0.48), Vector3(0.22, 0.30, 0.56), Vector3(-0.14, 0.30, 0.59)]:
				_ball(body, sp, Vector3(0.035, 0.035, 0.016), _p("gold"), Vector3(0, 0, 45.0), 6)
			# 红披肩（金边）
			_ball(body, Vector3(0.0, 1.50, 0.0), Vector3(0.49, 0.13, 0.38), _p("crimson"), Vector3.ZERO, 16)
			_torus(body, Vector3(0.0, 1.44, 0.0), 0.36, 0.47, _p("gold"), Vector3.ZERO, Vector3(1.0, 1.0, 0.80))
			_ball(body, Vector3(0.0, 1.50, 0.30), Vector3(0.055, 0.055, 0.03), _p("gold"), Vector3.ZERO, 8)
			# 高领
			_ball(body, Vector3(0.0, 1.60, -0.05), Vector3(0.27, 0.15, 0.24), blue, Vector3.ZERO, 12)
			# 头 / 白须 / 白眉
			_ball(body, Vector3(0.0, 1.74, 0.05), Vector3(0.155, 0.175, 0.155), _p("skin"), Vector3.ZERO, 14)
			_eyes(body, Vector3(0.0, 1.76, 0.185), 0.135, 0.05, _p("glow"), Color(0.10, 0.06, 0.03), 10.0)
			_ball(body, Vector3(0.0, 1.70, 0.21), Vector3(0.045, 0.055, 0.05), _p("skin").darkened(0.08), Vector3.ZERO, 8)
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.055, 1.80, 0.185), Vector3(sx * 0.115, 1.815, 0.155), Vector3(sx * 0.155, 1.80, 0.11)], [0.045, 0.05, 0.025], Color(0.90, 0.89, 0.86), 0.4, null, Vector3(0, 0, 1))
				_lock(body, [Vector3(sx * 0.03, 1.68, 0.205), Vector3(sx * 0.11, 1.65, 0.165), Vector3(sx * 0.16, 1.57, 0.12)], [0.04, 0.05, 0.02], Color(0.90, 0.89, 0.86), 0.4, null, Vector3(0, 0, 1))
			_lock(body, [Vector3(0.0, 1.65, 0.19), Vector3(0.0, 1.48, 0.30), Vector3(0.02, 1.24, 0.365), Vector3(0.0, 1.02, 0.365)], [0.16, 0.20, 0.16, 0.04], Color(0.92, 0.91, 0.88), 0.42, null, Vector3(0, 0, 1))
			# 宽檐尖帽 + 金箍 + 星点
			_cyl(body, Vector3(0.0, 1.94, 0.0), 0.46, 0.50, 0.06, blue.darkened(0.12), Vector3(-5.0, 0.0, 4.0), 20)
			_torus(body, Vector3(0.0, 1.94, 0.0), 0.44, 0.515, _p("gold"), Vector3(-5.0, 0.0, 4.0), Vector3(1.0, 1.0, 0.96))
			_cone(body, Vector3(0.0, 1.95, -0.01), Vector3(0.04, 2.36, -0.04), 0.235, blue, 14)
			_limb(body, Vector3(0.03, 2.34, -0.04), Vector3(0.16, 2.44, -0.07), 0.075, 0.035, blue, 9, false, false)
			_limb(body, Vector3(0.16, 2.44, -0.07), Vector3(0.30, 2.36, -0.10), 0.035, 0.012, blue, 8, false, true)
			_torus(body, Vector3(0.0, 1.995, -0.01), 0.18, 0.255, _p("gold"), Vector3(-5.0, 0.0, 4.0))
			for hp in [Vector3(-0.12, 2.10, 0.14), Vector3(0.10, 2.18, 0.11), Vector3(-0.02, 2.26, 0.07)]:
				_ball(body, hp, Vector3(0.032, 0.032, 0.018), _p("gold"), Vector3(0, 0, 30.0), 6)
			# 手臂 + 法杖（金色月牙 + 蓝晶）
			_mage_arm(1.0, blue, _p("gold"), _p("skin"))
			var ar := _mage_arm(-1.0, blue, _p("gold"), _p("skin"))
			var st := _staff(ar, Vector3(-0.26, -0.40, 0.24), -0.90, 0.86, _p("wood"), 0.048)
			_lock(st, [Vector3(-0.05, 1.04, 0.0), Vector3(-0.22, 0.99, 0.0), Vector3(-0.28, 0.84, 0.0), Vector3(-0.20, 0.72, 0.0), Vector3(-0.04, 0.86, 0.0)], [0.07, 0.085, 0.075, 0.055, 0.022], _p("gold"), 0.5, null, Vector3(0, 0, 1))
			_lock(st, [Vector3(0.05, 1.04, 0.0), Vector3(0.22, 0.99, 0.0), Vector3(0.28, 0.84, 0.0), Vector3(0.20, 0.72, 0.0), Vector3(0.04, 0.86, 0.0)], [0.07, 0.085, 0.075, 0.055, 0.022], _p("gold"), 0.5, null, Vector3(0, 0, 1))
			_ball(st, Vector3(0.0, 0.88, 0.04), Vector3(0.115, 0.135, 0.10), Color(0.42, 0.82, 1.0), Vector3.ZERO, 12)
			_ball(st, Vector3(-0.03, 0.91, 0.11), Vector3(0.035, 0.04, 0.025), Color(0.86, 0.97, 1.0), Vector3.ZERO, 8)
			_torus(st, Vector3(0.0, 0.86, 0.0), 0.05, 0.085, _p("gold"))
		1:
			# 精灵之森 · 森林祭司：树皮苔绿袍 + 鹿角 + 树叶披肩 + 发光绿晶法杖
			_design_h = 2.66
			var bark := _p("bark")
			var green := _p("leaf")
			var green_hi := _p("leaf_hi")
			_robe_cone(1.46, 0.05, 0.30, 0.60, bark, _p("bark_dk"), _p("bark_hi"), 7)
			_lock(body, [Vector3(0.0, 1.42, 0.30), Vector3(0.0, 1.05, 0.42), Vector3(0.0, 0.55, 0.56), Vector3(0.0, 0.14, 0.61)], [0.10, 0.13, 0.16, 0.11], green, 0.22, null, Vector3(0, 0, 1))
			for k in 2:
				var y0: float = 0.28 + 0.32 * float(k)
				_lock(body, [Vector3(-0.42, y0, 0.30), Vector3(-0.20, y0 + 0.10, 0.48), Vector3(0.08, y0 - 0.04, 0.54 + 0.05 * float(k)), Vector3(0.34, y0 + 0.08, 0.38)], [0.045, 0.06, 0.055, 0.035], _p("moss"), 0.4, null, Vector3(0, 0, 1))
			# 叶片披肩（沿肩一圈大叶子）
			for i in 9:
				var a: float = lerpf(-1.55, 1.55, float(i) / 8.0)
				var bx: float = sin(a) * 0.34
				var bz: float = cos(a) * 0.26
				_leaf(body, Vector3(bx, 1.56, bz), Vector3(sin(a) * 0.8, 0.35, cos(a) * 0.9), 0.42, 0.21, green_hi if i % 2 == 0 else green, Vector3(0.0, -0.06, 0.0))
				_leaf(body, Vector3(bx * 1.15, 1.47, bz * 1.15), Vector3(sin(a) * 0.85, -0.25, cos(a) * 0.9), 0.46, 0.20, green if i % 2 == 0 else _p("moss"), Vector3(0.0, -0.08, 0.0))
			# 苔木肩甲
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.36, 1.52, 0.02), Vector3(0.17, 0.14, 0.16), bark, Vector3.ZERO, 12)
				_ball(body, Vector3(sx * 0.37, 1.59, 0.02), Vector3(0.11, 0.06, 0.10), _p("moss"), Vector3.ZERO, 10)
			# 兜帽（深绿叶形）+ 木质面具脸
			_ball(body, Vector3(0.0, 1.66, -0.10), Vector3(0.30, 0.27, 0.25), _p("bark_dk"), Vector3.ZERO, 14)
			_ball(body, Vector3(0.0, 1.76, 0.06), Vector3(0.16, 0.18, 0.15), Color(0.72, 0.60, 0.42), Vector3.ZERO, 14)
			# 额前叶冠
			for i in 5:
				var la: float = lerpf(-1.0, 1.0, float(i) / 4.0)
				_leaf(body, Vector3(sin(la) * 0.12, 1.90, 0.05 + cos(la) * 0.10), Vector3(sin(la) * 0.7, 0.5, 0.5), 0.22, 0.12, green_hi if i % 2 == 0 else _p("moss"))
			_eyes(body, Vector3(0.0, 1.77, 0.19), 0.135, 0.052, _p("glow"), Color(0.06, 0.10, 0.04), 10.0)
			_lock(body, [Vector3(0.0, 1.73, 0.20), Vector3(0.0, 1.67, 0.20)], [0.035, 0.025], _p("bark"), 0.3, null, Vector3(0, 0, 1))
			_lock(body, [Vector3(0.0, 1.62, 0.17), Vector3(0.0, 1.44, 0.27), Vector3(0.02, 1.20, 0.33)], [0.14, 0.17, 0.03], _p("moss"), 0.36, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.09, 1.62, 0.14), Vector3(sx * 0.13, 1.46, 0.22), Vector3(sx * 0.15, 1.28, 0.26)], [0.08, 0.10, 0.025], green, 0.36, null, Vector3(0, 0, 1))
			# 鹿角（两枝主干 + 分叉）
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.10, 1.91, 0.03), Vector3(sx * 0.22, 2.08, 0.0), Vector3(sx * 0.30, 2.30, -0.05), Vector3(sx * 0.25, 2.55, -0.02), Vector3(sx * 0.12, 2.66, 0.02)], [0.10, 0.09, 0.075, 0.055, 0.012], Color(0.74, 0.65, 0.46), 0.72, null, Vector3(0, 0, 1))
				_lock(body, [Vector3(sx * 0.23, 2.10, -0.01), Vector3(sx * 0.38, 2.22, 0.02), Vector3(sx * 0.45, 2.40, 0.03)], [0.065, 0.045, 0.012], Color(0.74, 0.65, 0.46), 0.72, null, Vector3(0, 0, 1))
				_lock(body, [Vector3(sx * 0.29, 2.29, -0.04), Vector3(sx * 0.42, 2.42, -0.06), Vector3(sx * 0.48, 2.58, -0.04)], [0.06, 0.04, 0.012], Color(0.74, 0.65, 0.46), 0.72, null, Vector3(0, 0, 1))
				_leaf(body, Vector3(sx * 0.25, 2.55, -0.02), Vector3(sx * 0.6, 0.4, 0.5), 0.24, 0.13, green_hi)
				_leaf(body, Vector3(sx * 0.44, 2.39, 0.02), Vector3(sx * 0.8, -0.1, 0.5), 0.22, 0.12, green)
			# 手臂 + 绿晶法杖
			var al := _mage_arm(1.0, bark, _p("moss"), Color(0.72, 0.60, 0.42))
			_ball(al, Vector3(0.27, -0.44, 0.36), Vector3(0.105, 0.105, 0.105), _p("glow"), Vector3.ZERO, 12)
			_ball(al, Vector3(0.25, -0.42, 0.43), Vector3(0.035, 0.035, 0.02), Color(0.93, 1.0, 0.85), Vector3.ZERO, 8)
			var ar2 := _mage_arm(-1.0, bark, _p("moss"), Color(0.72, 0.60, 0.42))
			var st2 := _staff(ar2, Vector3(-0.26, -0.40, 0.24), -0.90, 0.82, _p("bark"), 0.05)
			_lock(st2, [Vector3(0.0, 0.80, 0.0), Vector3(0.10, 0.95, 0.02), Vector3(0.03, 1.12, 0.04), Vector3(-0.10, 1.18, 0.02)], [0.07, 0.065, 0.05, 0.018], _p("bark_hi"), 0.65, null, Vector3(0, 0, 1))
			_lock(st2, [Vector3(0.0, 0.80, 0.0), Vector3(-0.10, 0.95, 0.02), Vector3(-0.04, 1.10, 0.04), Vector3(0.08, 1.16, 0.02)], [0.07, 0.065, 0.05, 0.018], _p("bark_hi"), 0.65, null, Vector3(0, 0, 1))
			_ball(st2, Vector3(0.0, 1.02, 0.05), Vector3(0.115, 0.125, 0.105), _p("glow"), Vector3.ZERO, 12)
			_ball(st2, Vector3(-0.03, 1.05, 0.13), Vector3(0.035, 0.035, 0.025), Color(0.92, 1.0, 0.82), Vector3.ZERO, 8)
			_leaf(st2, Vector3(0.05, 0.86, 0.02), Vector3(0.8, 0.4, 0.3), 0.22, 0.11, green_hi)
			_leaf(st2, Vector3(-0.05, 0.86, 0.02), Vector3(-0.8, 0.4, 0.3), 0.20, 0.10, green)
		2:
			# 矮人国 · 符文铁匠：宽厚矮人身材 + 牛角铁盔 + 橙色大胡子 + 符文战锤 + 圆盾
			_design_h = 2.22
			var iron := _p("iron")
			var iron_hi := _p("iron_hi")
			var leather := _p("leather")
			_ball(body, Vector3(0.0, 1.14, 0.0), Vector3(0.52, 0.55, 0.42), leather, Vector3.ZERO, 16)
			_cyl(body, Vector3(0.0, 0.62, 0.0), 0.44, 0.60, 0.95, iron, Vector3.ZERO, 16)
			for row in 3:
				for i in 10:
					var a: float = TAU * (float(i) + 0.5 * float(row % 2)) / 10.0
					var rr: float = 0.45 + 0.045 * float(row)
					var yy: float = 0.95 - 0.25 * float(row)
					_ball(body, Vector3(sin(a) * rr, yy, cos(a) * rr * 0.82), Vector3(0.10, 0.13, 0.045), iron_hi if row == 0 else iron, Vector3.ZERO, 8)
			_lock(body, [Vector3(0.0, 1.05, 0.41), Vector3(0.0, 0.72, 0.52), Vector3(0.0, 0.34, 0.56)], [0.26, 0.32, 0.28], leather.darkened(0.15), 0.2, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.25, 0.14, 0.12), Vector3(0.19, 0.14, 0.28), _p("iron_dk"), Vector3.ZERO, 12)
				_box(body, Vector3(sx * 0.25, 0.12, 0.30), Vector3(0.30, 0.16, 0.20), _p("iron_dk"), Vector3.ZERO)
			_ball(body, Vector3(0.0, 1.52, 0.0), Vector3(0.60, 0.16, 0.44), _p("beard").darkened(0.28), Vector3.ZERO, 16)
			_ball(body, Vector3(0.0, 1.22, 0.26), Vector3(0.33, 0.30, 0.20), iron, Vector3.ZERO, 14)
			_torus(body, Vector3(0.0, 1.25, 0.31), 0.16, 0.24, _p("gold"), Vector3(90.0, 0.0, 0.0), Vector3(1.0, 1.0, 0.9))
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.50, 1.40, 0.0), Vector3(0.24, 0.20, 0.24), iron_hi, Vector3.ZERO, 12)
				_torus(body, Vector3(sx * 0.50, 1.30, 0.0), 0.17, 0.25, _p("gold"), Vector3.ZERO, Vector3(1.0, 1.0, 0.9))
			_torus(body, Vector3(0.0, 1.00, 0.0), 0.43, 0.52, _p("iron_dk"), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
			_box(body, Vector3(0.0, 1.00, 0.44), Vector3(0.18, 0.16, 0.05), _p("gold"), Vector3.ZERO)
			_box(body, Vector3(0.0, 1.00, 0.47), Vector3(0.09, 0.08, 0.03), _p("iron_dk"), Vector3.ZERO)
			_ball(body, Vector3(0.0, 1.72, 0.08), Vector3(0.19, 0.19, 0.18), Color(0.86, 0.65, 0.50), Vector3.ZERO, 14)
			_ball(body, Vector3(0.0, 1.69, 0.27), Vector3(0.075, 0.07, 0.075), Color(0.90, 0.62, 0.46), Vector3.ZERO, 10)
			_eyes(body, Vector3(0.0, 1.75, 0.235), 0.145, 0.042, _p("ember"), Color(0.08, 0.04, 0.02), 14.0)
			# 大胡子：中央大辫 + 两侧粗辫（带金环）
			_lock(body, [Vector3(0.0, 1.63, 0.20), Vector3(0.0, 1.45, 0.34), Vector3(0.0, 1.22, 0.42), Vector3(0.02, 1.02, 0.44)], [0.28, 0.36, 0.32, 0.14], _p("beard"), 0.45, null, Vector3(0, 0, 1))
			_torus(body, Vector3(0.0, 1.22, 0.43), 0.10, 0.17, _p("gold"), Vector3(82.0, 0.0, 0.0))
			_torus(body, Vector3(0.0, 1.08, 0.44), 0.08, 0.14, _p("gold"), Vector3(82.0, 0.0, 0.0))
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.16, 1.62, 0.16), Vector3(sx * 0.22, 1.42, 0.26), Vector3(sx * 0.24, 1.20, 0.30), Vector3(sx * 0.22, 1.04, 0.30)], [0.13, 0.15, 0.12, 0.05], _p("beard_hi"), 0.48, null, Vector3(0, 0, 1))
				_torus(body, Vector3(sx * 0.24, 1.20, 0.30), 0.045, 0.08, _p("gold"), Vector3(80.0, 0.0, sx * 12.0))
				_lock(body, [Vector3(sx * 0.02, 1.66, 0.24), Vector3(sx * 0.10, 1.63, 0.26), Vector3(sx * 0.19, 1.66, 0.20)], [0.055, 0.07, 0.025], _p("beard_hi"), 0.4, null, Vector3(0, 0, 1))
				_lock(body, [Vector3(sx * 0.065, 1.80, 0.235), Vector3(sx * 0.125, 1.815, 0.19), Vector3(sx * 0.17, 1.80, 0.13)], [0.045, 0.055, 0.025], _p("beard"), 0.45, null, Vector3(0, 0, 1))
			# 牛角铁盔
			_ball(body, Vector3(0.0, 1.87, 0.06), Vector3(0.225, 0.15, 0.225), iron_hi, Vector3.ZERO, 14)
			_torus(body, Vector3(0.0, 1.79, 0.06), 0.19, 0.26, _p("gold"), Vector3.ZERO, Vector3(1.0, 1.0, 0.95))
			_box(body, Vector3(0.0, 1.72, 0.285), Vector3(0.055, 0.17, 0.05), iron_hi, Vector3(0, 0, 0))
			_ball(body, Vector3(0.0, 1.93, 0.28), Vector3(0.04, 0.04, 0.025), _p("gold"), Vector3.ZERO, 8)
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.20, 1.88, 0.04), Vector3(sx * 0.36, 1.95, 0.02), Vector3(sx * 0.44, 2.10, 0.0), Vector3(sx * 0.36, 2.22, 0.0)], [0.115, 0.10, 0.07, 0.018], Color(0.86, 0.80, 0.66), 0.72, null, Vector3(0, 0, 1))
			# 手臂（粗壮铁臂 + 护腕）
			var al := _mage_arm(1.0, iron, _p("gold"), Color(0.86, 0.65, 0.50), 1.42)
			al.position = Vector3(0.50, 1.38, 0.02)
			# 圆盾挂在左臂外侧
			_cyl(al, Vector3(0.33, -0.28, 0.12), 0.36, 0.38, 0.08, iron, Vector3(0.0, 0.0, 78.0), 16)
			_torus(al, Vector3(0.375, -0.28, 0.12), 0.30, 0.40, _p("gold"), Vector3(0.0, 0.0, 78.0))
			_ball(al, Vector3(0.40, -0.28, 0.12), Vector3(0.09, 0.12, 0.12), iron_hi, Vector3.ZERO, 10)
			_ball(al, Vector3(0.435, -0.28, 0.12), Vector3(0.04, 0.055, 0.055), _p("ember"), Vector3.ZERO, 8)
			var ar := _mage_arm(-1.0, iron, _p("gold"), Color(0.86, 0.65, 0.50), 1.42)
			ar.position = Vector3(-0.50, 1.38, 0.02)
			# 符文战锤（粗柄 + 大铁锤头 + 发光符文条）
			var st := _staff(ar, Vector3(-0.28, -0.38, 0.24), -0.82, 0.62, _p("leather"), 0.06, false)
			_box(st, Vector3(0.0, 0.66, 0.0), Vector3(0.62, 0.34, 0.34), iron, Vector3(0, 0, -8.0))
			_box(st, Vector3(-0.27, 0.70, 0.0), Vector3(0.10, 0.42, 0.42), _p("gold"), Vector3(0, 0, -8.0))
			_box(st, Vector3(0.27, 0.62, 0.0), Vector3(0.10, 0.42, 0.42), _p("gold"), Vector3(0, 0, -8.0))
			_box(st, Vector3(0.0, 0.66, 0.18), Vector3(0.34, 0.10, 0.03), _p("forge"), Vector3(0, 0, -8.0))
			_box(st, Vector3(0.0, 0.66, -0.18), Vector3(0.34, 0.10, 0.03), _p("ember"), Vector3(0, 0, -8.0))
			_cone(st, Vector3(0.0, 0.66, 0.17), Vector3(0.0, 0.66, 0.36), 0.12, iron_hi, 6)
			_torus(st, Vector3(0.0, 0.42, 0.0), 0.07, 0.12, _p("gold"))
		3:
			# 女巫谷 · 女巫：大弯尖帽 + 紫黑长裙 + 披风 + 月牙紫晶法杖 + 药瓶
			_design_h = 2.56
			var black := _p("black")
			var pur := _p("purple")
			var pur_hi := _p("purple_hi")
			var pur_dk := _p("purple_dk")
			_robe_cone(1.42, 0.05, 0.28, 0.60, pur_dk, black, pur, 7)
			_lock(body, [Vector3(0.0, 1.35, 0.31), Vector3(0.0, 0.98, 0.45), Vector3(0.0, 0.50, 0.585), Vector3(0.0, 0.10, 0.62)], [0.16, 0.22, 0.28, 0.20], pur_hi, 0.2, null, Vector3(0, 0, 1))
			_torus(body, Vector3(0.0, 1.16, 0.0), 0.25, 0.34, black, Vector3.ZERO, Vector3(1.0, 1.0, 0.85))
			_box(body, Vector3(0.0, 1.16, 0.345), Vector3(0.11, 0.12, 0.045), _p("gold"), Vector3.ZERO)
			_box(body, Vector3(0.0, 1.16, 0.375), Vector3(0.05, 0.055, 0.025), pur_hi, Vector3.ZERO)
			_cyl(body, Vector3(0.0, 1.32, 0.02), 0.24, 0.29, 0.36, black, Vector3.ZERO, 14)
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.05, 1.46, 0.20), Vector3(sx * 0.11, 1.58, 0.08), Vector3(sx * 0.20, 1.72, -0.06)], [0.11, 0.13, 0.03], pur_dk, 0.4, null, Vector3(0, 0, 1))
				_ball(body, Vector3(sx * 0.31, 1.47, 0.0), Vector3(0.16, 0.12, 0.15), pur, Vector3.ZERO, 12)
				_torus(body, Vector3(sx * 0.31, 1.42, 0.0), 0.11, 0.17, black, Vector3.ZERO, Vector3(1.0, 1.0, 0.9))
			# 披风（背后飘落，星点）
			_lock(body, [Vector3(0.0, 1.48, -0.20), Vector3(0.06, 1.10, -0.42), Vector3(-0.04, 0.60, -0.55), Vector3(0.08, 0.16, -0.62)], [0.44, 0.62, 0.70, 0.50], pur_dk, 0.18, null, Vector3(0, 0, -1))
			for sp in [Vector3(-0.14, 1.10, -0.405), Vector3(0.18, 0.86, -0.49), Vector3(-0.06, 0.55, -0.56), Vector3(0.15, 0.35, -0.605)]:
				_ball(body, sp, Vector3(0.035, 0.035, 0.02), Color(0.95, 0.88, 0.58), Vector3(0, 0, 30.0), 6)
			# 头：苍白脸 + 洋红魔眼 + 深色唇 + 淡紫长发
			_ball(body, Vector3(0.0, 1.74, 0.06), Vector3(0.155, 0.18, 0.155), _p("pale"), Vector3.ZERO, 14)
			_eyes(body, Vector3(0.0, 1.76, 0.195), 0.135, 0.055, _p("magenta"), Color(0.12, 0.03, 0.10), 14.0)
			_lock(body, [Vector3(-0.045, 1.665, 0.19), Vector3(0.0, 1.645, 0.21), Vector3(0.045, 1.665, 0.19)], [0.022, 0.032, 0.022], Color(0.32, 0.07, 0.22), 0.35, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.03, 1.785, 0.20), Vector3(sx * 0.10, 1.795, 0.17), Vector3(sx * 0.145, 1.815, 0.12)], [0.022, 0.028, 0.010], black, 0.35, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.11, 1.86, 0.06), Vector3(sx * 0.185, 1.72, 0.10), Vector3(sx * 0.20, 1.54, 0.14), Vector3(sx * 0.18, 1.36, 0.15)], [0.13, 0.15, 0.12, 0.035], _p("hair"), 0.42, null, Vector3(0, 0, 1))
				_lock(body, [Vector3(sx * 0.12, 1.86, -0.04), Vector3(sx * 0.19, 1.68, -0.12), Vector3(sx * 0.22, 1.46, -0.20), Vector3(sx * 0.19, 1.22, -0.26)], [0.14, 0.16, 0.13, 0.04], _p("hair").darkened(0.12), 0.42, null, Vector3(0, 0, 1))
			# 大女巫尖帽（宽波浪帽檐 + 紫带金扣 + 弯折帽尖）
			_cyl(body, Vector3(0.02, 1.96, -0.02), 0.52, 0.58, 0.055, black, Vector3(-6.0, 0.0, -4.0), 20)
			_torus(body, Vector3(0.02, 1.96, -0.02), 0.50, 0.60, pur_dk, Vector3(-6.0, 0.0, -4.0), Vector3(1.0, 1.0, 0.96))
			_cone(body, Vector3(0.02, 1.97, -0.02), Vector3(0.02, 2.30, -0.04), 0.26, black, 14)
			_limb(body, Vector3(0.02, 2.28, -0.04), Vector3(0.14, 2.44, -0.08), 0.10, 0.065, black, 10, false, false)
			_limb(body, Vector3(0.14, 2.44, -0.08), Vector3(0.30, 2.46, -0.10), 0.065, 0.03, black, 9, false, false)
			_limb(body, Vector3(0.30, 2.46, -0.10), Vector3(0.42, 2.34, -0.12), 0.03, 0.010, black, 8, false, true)
			_torus(body, Vector3(0.02, 2.02, -0.02), 0.20, 0.275, pur_hi, Vector3(-6.0, 0.0, -4.0))
			_box(body, Vector3(0.02, 2.03, 0.265), Vector3(0.10, 0.12, 0.04), _p("gold"), Vector3(-6.0, 0.0, -4.0))
			_box(body, Vector3(0.02, 2.03, 0.295), Vector3(0.045, 0.055, 0.02), pur_hi, Vector3(-6.0, 0.0, -4.0))
			_ball(body, Vector3(0.30, 2.395, -0.06), Vector3(0.04, 0.04, 0.04), _p("gold"), Vector3.ZERO, 8)
			# 手臂：左手托毒药瓶，右手弯月法杖
			var al := _mage_arm(1.0, pur_dk, pur_hi, _p("pale"))
			_ball(al, Vector3(0.27, -0.40, 0.31), Vector3(0.075, 0.10, 0.075), _p("toxic"), Vector3.ZERO, 10)
			_cyl(al, Vector3(0.27, -0.31, 0.31), 0.03, 0.04, 0.07, _p("pale"), Vector3.ZERO, 8)
			_ball(al, Vector3(0.27, -0.27, 0.31), Vector3(0.035, 0.025, 0.035), Color(0.42, 0.28, 0.18), Vector3.ZERO, 6)
			var ar := _mage_arm(-1.0, pur_dk, pur_hi, _p("pale"))
			var st := _staff(ar, Vector3(-0.26, -0.40, 0.24), -0.90, 0.88, _p("black").lightened(0.10), 0.048)
			_lock(st, [Vector3(-0.04, 1.02, 0.0), Vector3(-0.24, 1.02, 0.0), Vector3(-0.33, 0.86, 0.0), Vector3(-0.26, 0.70, 0.0), Vector3(-0.06, 0.76, 0.0)], [0.07, 0.09, 0.08, 0.06, 0.02], _p("gold"), 0.5, null, Vector3(0, 0, 1))
			_lock(st, [Vector3(0.04, 1.02, 0.0), Vector3(0.22, 1.02, 0.0), Vector3(0.30, 0.88, 0.0), Vector3(0.24, 0.74, 0.0), Vector3(0.08, 0.78, 0.0)], [0.07, 0.085, 0.075, 0.055, 0.02], _p("gold"), 0.5, null, Vector3(0, 0, 1))
			_ball(st, Vector3(0.0, 0.88, 0.04), Vector3(0.11, 0.13, 0.10), _p("magenta"), Vector3.ZERO, 12)
			_ball(st, Vector3(-0.03, 0.91, 0.115), Vector3(0.032, 0.036, 0.025), Color(1.0, 0.86, 0.95), Vector3.ZERO, 8)
			_limb(st, Vector3(0.16, 0.66, 0.02), Vector3(0.16, 0.48, 0.05), 0.012, 0.012, _p("gold"), 5)
			_ball(st, Vector3(0.16, 0.42, 0.06), Vector3(0.065, 0.08, 0.065), _p("cyan"), Vector3.ZERO, 10)
			_torus(st, Vector3(0.16, 0.49, 0.05), 0.045, 0.075, _p("gold"), Vector3(90.0, 0.0, 0.0))
		4:
			# 魔王城 · 魔殿咒术师：黑红兜帽长袍 + 破洞公羊角 + 骷髅法杖 + 燃烧红眼 + 浮空余烬
			_design_h = 2.34
			var robe := _p("dark")
			var wine := _p("wine")
			var crim := _p("crimson")
			_robe_cone(1.44, 0.05, 0.30, 0.60, robe, crim, wine, 7)
			_lock(body, [Vector3(0.0, 1.40, 0.30), Vector3(0.0, 1.04, 0.43), Vector3(0.0, 0.54, 0.57), Vector3(0.0, 0.14, 0.61)], [0.16, 0.20, 0.24, 0.16], crim, 0.22, null, Vector3(0, 0, 1))
			for i in 5:
				var a: float = lerpf(-0.7, 0.7, float(i) / 4.0)
				_cone(body, Vector3(sin(a) * 0.22, 1.42 + cos(a) * 0.10, 0.28 + cos(a) * 0.07), Vector3(sin(a) * 0.20, 1.30, 0.34 + cos(a) * 0.06), 0.038, _p("bone"), 6)
			_ball(body, Vector3(0.0, 1.08, 0.40), Vector3(0.10, 0.095, 0.07), _p("bone"), Vector3.ZERO, 10)
			_ball(body, Vector3(-0.035, 1.09, 0.465), Vector3(0.024, 0.028, 0.02), Color(0.06, 0.03, 0.03), Vector3.ZERO, 6)
			_ball(body, Vector3(0.035, 1.09, 0.465), Vector3(0.024, 0.028, 0.02), Color(0.06, 0.03, 0.03), Vector3.ZERO, 6)
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.34, 1.48, 0.0), Vector3(0.21, 0.16, 0.19), robe.lightened(0.06), Vector3.ZERO, 12)
				_cone(body, Vector3(sx * 0.36, 1.54, 0.0), Vector3(sx * 0.48, 1.76, -0.04), 0.085, _p("horn"), 7)
				_cone(body, Vector3(sx * 0.43, 1.50, 0.0), Vector3(sx * 0.62, 1.63, -0.02), 0.065, _p("horn"), 7)
				_cone(body, Vector3(sx * 0.30, 1.54, -0.08), Vector3(sx * 0.36, 1.75, -0.16), 0.065, _p("horn"), 7)
			_ball(body, Vector3(0.0, 1.71, -0.13), Vector3(0.31, 0.34, 0.28), robe, Vector3.ZERO, 14)
			_cone(body, Vector3(0.0, 1.88, -0.22), Vector3(0.0, 2.18, -0.46), 0.20, robe, 10)
			_ball(body, Vector3(0.0, 1.74, 0.10), Vector3(0.155, 0.185, 0.14), Color(0.045, 0.035, 0.05), Vector3.ZERO, 14)
			_eyes(body, Vector3(0.0, 1.77, 0.195), 0.135, 0.058, _p("ember"), Color(0.20, 0.02, 0.02), 16.0)
			_lock(body, [Vector3(-0.17, 1.90, 0.10), Vector3(0.0, 1.98, 0.13), Vector3(0.17, 1.90, 0.10)], [0.065, 0.08, 0.065], wine, 0.4, null, Vector3(0, 1, 0.4))
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.16, 1.84, 0.02), Vector3(sx * 0.34, 1.86, -0.02), Vector3(sx * 0.46, 1.76, 0.0), Vector3(sx * 0.44, 1.62, 0.06), Vector3(sx * 0.33, 1.58, 0.12)], [0.12, 0.12, 0.10, 0.07, 0.02], _p("horn"), 0.76, null, Vector3(0, 0, 1))
				_torus(body, Vector3(sx * 0.355, 1.80, 0.0), 0.055, 0.095, _p("ember"), Vector3(0.0, 0.0, sx * 65.0))
			_lock(body, [Vector3(0.0, 1.46, -0.22), Vector3(0.06, 1.08, -0.42), Vector3(-0.04, 0.60, -0.56), Vector3(0.04, 0.16, -0.65)], [0.46, 0.62, 0.68, 0.46], wine, 0.18, null, Vector3(0, 0, -1))
			for i in 3:
				var tx: float = -0.30 + 0.30 * float(i)
				_cone(body, Vector3(tx, 0.24, -0.62), Vector3(tx - 0.06, 0.02, -0.68), 0.09, crim, 5)
			var al := _mage_arm(1.0, robe, crim, _p("bone"))
			_ball(al, Vector3(0.27, -0.42, 0.34), Vector3(0.085, 0.10, 0.085), _p("ember"), Vector3.ZERO, 10)
			_cone(al, Vector3(0.27, -0.36, 0.34), Vector3(0.28, -0.22, 0.36), 0.055, _p("glow"), 6)
			var ar := _mage_arm(-1.0, robe, crim, _p("bone"))
			var st := _staff(ar, Vector3(-0.26, -0.40, 0.24), -0.90, 0.82, _p("horn"), 0.05)
			_ball(st, Vector3(0.0, 0.92, 0.02), Vector3(0.125, 0.125, 0.115), _p("bone"), Vector3.ZERO, 12)
			_box(st, Vector3(0.0, 0.82, 0.05), Vector3(0.11, 0.075, 0.08), _p("bone"), Vector3.ZERO)
			_ball(st, Vector3(-0.05, 0.925, 0.12), Vector3(0.032, 0.038, 0.025), _p("ember"), Vector3.ZERO, 8)
			_ball(st, Vector3(0.05, 0.925, 0.12), Vector3(0.032, 0.038, 0.025), _p("ember"), Vector3.ZERO, 8)
			_cone(st, Vector3(0.0, 1.02, 0.0), Vector3(0.0, 1.30, -0.02), 0.13, _p("crimson"), 7)
			_cone(st, Vector3(0.0, 1.03, 0.0), Vector3(0.0, 1.20, 0.0), 0.075, _p("ember"), 6)
			_ball(st, Vector3(-0.10, 0.76, 0.02), Vector3(0.04, 0.04, 0.04), _p("gold"), Vector3.ZERO, 6)
			_ball(st, Vector3(0.10, 0.76, 0.02), Vector3(0.04, 0.04, 0.04), _p("gold"), Vector3.ZERO, 6)
			for ep in [Vector3(0.46, 1.62, 0.18), Vector3(-0.48, 1.38, 0.24), Vector3(0.38, 1.20, -0.22), Vector3(-0.40, 1.86, 0.02)]:
				_ball(body, ep, Vector3(0.045, 0.06, 0.045), _p("ember"), Vector3.ZERO, 8)


# ================================================================ 3. 重甲暴徒类（每层主题）

func _brute_legs(sx: float, thigh_col: Color, boot_col: Color, hip_y: float = 1.08, r: float = 0.22) -> void:
	# 粗壮腿：大腿甲 + 膝甲 + 高靴/蹄
	_limb(body, Vector3(sx * 0.27, hip_y, 0.0), Vector3(sx * 0.29, 0.60, 0.06), r * 1.15, r, thigh_col, 12)
	_ball(body, Vector3(sx * 0.29, 0.58, 0.12), Vector3(r * 1.02, r * 0.85, r * 1.0), thigh_col.lightened(0.05), Vector3.ZERO, 12)
	_limb(body, Vector3(sx * 0.29, 0.54, 0.04), Vector3(sx * 0.30, 0.20, 0.04), r * 0.98, r * 0.86, boot_col, 12)
	_ball(body, Vector3(sx * 0.30, 0.13, 0.14), Vector3(r * 1.05, 0.14, r * 1.45), boot_col, Vector3.ZERO, 12)


func _brute_arm(sx: float, shoulder: Vector3, upper_col: Color, fore_col: Color, hand_col: Color, r: float = 0.24, hand_scale: float = 1.0) -> Node3D:
	var arm := Node3D.new()
	arm.name = "ArmL" if sx > 0.0 else "ArmR"
	arm.position = shoulder
	body.add_child(arm)
	_arm_nodes.append(arm)
	_limb(arm, Vector3.ZERO, Vector3(sx * 0.08, -0.42, 0.05), r * 1.06, r * 0.92, upper_col, 12)
	_ball(arm, Vector3(sx * 0.08, -0.42, 0.05), Vector3.ONE * r * 0.98, upper_col.lightened(0.04), Vector3.ZERO, 12)
	_limb(arm, Vector3(sx * 0.08, -0.42, 0.05), Vector3(sx * 0.04, -0.84, 0.18), r * 0.95, r * 0.80, fore_col, 12)
	_ball(arm, Vector3(sx * 0.04, -0.92, 0.21), Vector3(r * 0.92, r * 0.82, r * 0.95) * hand_scale, hand_col, Vector3.ZERO, 12, "Hand")
	return arm


func _build_brute() -> void:
	match _theme:
		0:
			# 王都 · 叛军重甲兵：铆钉钢板甲 + 复面壶盔红缨 + 破红罩袍 + 巨战锤
			_design_h = 2.52
			var steel := _p("steel")
			var steel_hi := _p("steel_hi")
			var steel_dk := _p("steel_dk")
			var red := _p("crimson")
			var gold := _p("gold")
			for sx in [-1.0, 1.0]:
				_brute_legs(sx, steel_dk, steel)
				_box(body, Vector3(sx * 0.30, 0.16, 0.34), Vector3(0.26, 0.14, 0.16), steel_hi, Vector3.ZERO)
				_cone(body, Vector3(sx * 0.29, 0.66, 0.26), Vector3(sx * 0.29, 0.78, 0.42), 0.075, gold, 6)
			# 腰甲 + 破红罩袍（前后）
			_cyl(body, Vector3(0.0, 1.06, 0.0), 0.42, 0.48, 0.32, steel_dk, Vector3.ZERO, 14)
			_torus(body, Vector3(0.0, 1.22, 0.0), 0.41, 0.50, _p("leather"), Vector3.ZERO, Vector3(1.0, 1.0, 0.88))
			_box(body, Vector3(0.0, 1.22, 0.43), Vector3(0.16, 0.14, 0.05), gold, Vector3.ZERO)
			_lock(body, [Vector3(0.0, 1.24, 0.40), Vector3(0.0, 0.98, 0.49), Vector3(0.02, 0.68, 0.52), Vector3(-0.02, 0.50, 0.51)], [0.26, 0.30, 0.24, 0.06], red, 0.2, null, Vector3(0, 0, 1))
			_lock(body, [Vector3(0.0, 1.22, -0.40), Vector3(0.03, 0.92, -0.50), Vector3(-0.02, 0.60, -0.52)], [0.34, 0.40, 0.26], red.darkened(0.14), 0.18, null, Vector3(0, 0, -1))
			# 罩袍金徽（王冠 + 竖剑纹）
			_crown(body, Vector3(0.0, 0.98, 0.505), 0.09, 0.09, gold, 4)
			_box(body, Vector3(0.0, 0.84, 0.535), Vector3(0.035, 0.16, 0.02), gold, Vector3(0, 0, 0))
			_box(body, Vector3(0.0, 0.91, 0.54), Vector3(0.13, 0.03, 0.02), gold, Vector3.ZERO)
			# 胸甲 + 腹甲 + 胸板
			_ball(body, Vector3(0.0, 1.36, 0.0), Vector3(0.44, 0.28, 0.38), steel_dk, Vector3.ZERO, 14)
			_ball(body, Vector3(0.0, 1.66, 0.0), Vector3(0.54, 0.44, 0.42), steel, Vector3.ZERO, 16)
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.21, 1.76, 0.25), Vector3(0.28, 0.22, 0.20), steel_hi, Vector3(0, 0, sx * 8.0), 12)
				for rv in [Vector3(sx * 0.38, 1.58, 0.31), Vector3(sx * 0.30, 1.44, 0.35), Vector3(sx * 0.16, 1.86, 0.36)]:
					_ball(body, rv, Vector3.ONE * 0.032, gold, Vector3.ZERO, 6)
			_lock(body, [Vector3(0.0, 1.98, 0.26), Vector3(0.0, 1.70, 0.41), Vector3(0.0, 1.42, 0.40)], [0.055, 0.07, 0.05], gold, 0.35, null, Vector3(0, 0, 1))
			# 大肩甲（双层板 + 金边 + 尖刺）
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.56, 1.92, 0.0), Vector3(0.31, 0.25, 0.29), steel, Vector3.ZERO, 14)
				_ball(body, Vector3(sx * 0.62, 1.82, 0.0), Vector3(0.25, 0.18, 0.25), steel_hi, Vector3.ZERO, 12)
				_torus(body, Vector3(sx * 0.57, 1.80, 0.0), 0.22, 0.31, gold, Vector3.ZERO, Vector3(1.0, 1.0, 0.94))
				_cone(body, Vector3(sx * 0.58, 2.08, 0.0), Vector3(sx * 0.66, 2.30, -0.02), 0.075, steel_hi, 7)
			# 头 + 胡须 + 眼 + 壶盔（红缨 + 护鼻）
			_ball(body, Vector3(0.0, 2.10, 0.02), Vector3(0.19, 0.20, 0.18), _p("skin"), Vector3.ZERO, 14)
			_eyes(body, Vector3(0.0, 2.13, 0.185), 0.14, 0.045, _p("glow"), Color(0.10, 0.06, 0.03), 10.0)
			_lock(body, [Vector3(-0.12, 2.02, 0.15), Vector3(0.0, 1.92, 0.20), Vector3(0.12, 2.02, 0.15)], [0.06, 0.08, 0.06], _p("wood"), 0.45, null, Vector3(0, 0, 1))
			_ball(body, Vector3(0.0, 2.10, 0.195), Vector3(0.04, 0.06, 0.05), _p("skin").darkened(0.1), Vector3.ZERO, 8)
			_ball(body, Vector3(0.0, 2.28, 0.02), Vector3(0.245, 0.19, 0.235), steel_hi, Vector3.ZERO, 14, "Helm")
			_torus(body, Vector3(0.0, 2.17, 0.02), 0.20, 0.31, steel_dk, Vector3.ZERO, Vector3(1.0, 1.0, 0.94))
			_box(body, Vector3(0.0, 2.17, 0.245), Vector3(0.05, 0.20, 0.05), gold, Vector3.ZERO)
			_box(body, Vector3(0.0, 2.42, 0.02), Vector3(0.06, 0.27, 0.38), steel, Vector3.ZERO)
			_ball(body, Vector3(0.0, 2.38, 0.24), Vector3(0.045, 0.05, 0.03), gold, Vector3.ZERO, 8)
			# 红缨（从头盔后拖出）
			_lock(body, [Vector3(0.0, 2.48, -0.06), Vector3(0.02, 2.50, -0.16), Vector3(-0.04, 2.36, -0.30), Vector3(-0.10, 2.14, -0.36)], [0.09, 0.13, 0.11, 0.04], red, 0.55, null, Vector3(0, 0, -1))
			# 左臂 + 右臂（持巨战锤）
			_brute_arm(1.0, Vector3(0.56, 1.88, 0.0), steel_dk, steel, steel_dk, 0.22)
			var ar := _brute_arm(-1.0, Vector3(-0.56, 1.88, 0.0), steel_dk, steel, steel_dk, 0.22)
			# 战锤（挂在右臂手部）
			var wp := Node3D.new()
			wp.position = Vector3(-0.04, -0.92, 0.22)
			wp.rotation_degrees = Vector3(0.0, 0.0, 8.0)
			ar.add_child(wp)
			_limb(wp, Vector3(0.0, -0.70, 0.0), Vector3(0.0, 0.94, 0.0), 0.055, 0.065, _p("wood"), 10)
			for gy in [-0.30, 0.10, 0.50, 0.80]:
				_torus(wp, Vector3(0.0, gy, 0.0), 0.05, 0.085, _p("leather").darkened(0.12))
			_box(wp, Vector3(0.0, 1.0, 0.0), Vector3(0.66, 0.32, 0.36), steel, Vector3.ZERO)
			_box(wp, Vector3(-0.34, 1.0, 0.0), Vector3(0.11, 0.40, 0.44), gold, Vector3.ZERO)
			_box(wp, Vector3(0.34, 1.0, 0.0), Vector3(0.11, 0.40, 0.44), gold, Vector3.ZERO)
			_box(wp, Vector3(0.0, 1.0, 0.19), Vector3(0.40, 0.08, 0.03), steel_hi, Vector3.ZERO)
			_box(wp, Vector3(0.0, 1.0, -0.19), Vector3(0.40, 0.08, 0.03), steel_hi, Vector3.ZERO)
			_cone(wp, Vector3(0.0, 1.15, 0.0), Vector3(0.0, 1.38, 0.0), 0.10, steel_hi, 7)
			_cone(wp, Vector3(0.0, 0.84, 0.0), Vector3(0.0, 0.68, 0.0), 0.08, steel_dk, 7)
		1:
			# 精灵之森 · 荆棘树精：树皮巨躯 + 发光绿眼 + 枯枝冠 + 苔藓毒菇 + 藤蔓棘臂
			_design_h = 2.62
			body.scale = Vector3(1.22, 1.0, 1.16)
			var bark := _p("bark")
			var bark_hi := _p("bark_hi")
			var bark_dk := _p("bark_dk")
			var leafy := _p("leaf")
			var leaf_hi := _p("leaf_hi")
			# 树根足（4 条根腿）
			for sx in [-1.0, 1.0]:
				_limb(body, Vector3(sx * 0.10, 0.85, 0.0), Vector3(sx * 0.46, 0.06, 0.16), 0.34, 0.20, bark_dk, 12)
				_limb(body, Vector3(sx * 0.16, 0.72, 0.04), Vector3(sx * 0.42, 0.05, 0.46), 0.26, 0.15, bark, 12)
				_limb(body, Vector3(sx * 0.16, 0.72, -0.05), Vector3(sx * 0.40, 0.05, -0.40), 0.26, 0.15, bark, 12)
				for k in 3:
					_cone(body, Vector3(sx * (0.34 + 0.05 * float(k)), 0.12, 0.16 + 0.14 * float(k)), Vector3(sx * (0.60 + 0.04 * float(k)), 0.03, 0.28 + 0.20 * float(k)), 0.10, bark_dk, 7)
			# 巨树干躯干（自下而上收束）
			_limb(body, Vector3(0.0, 0.52, 0.0), Vector3(0.0, 1.20, 0.0), 0.50, 0.44, bark, 16)
			_limb(body, Vector3(0.0, 1.18, 0.0), Vector3(0.0, 1.82, 0.0), 0.44, 0.40, bark, 16)
			_limb(body, Vector3(0.0, 1.80, 0.0), Vector3(0.0, 2.18, 0.0), 0.38, 0.30, bark_hi, 16)
			# 树皮纵纹（深/浅条）
			for i in 8:
				var a: float = TAU * float(i) / 8.0 + 0.25
				if absf(cos(a)) > 0.72:
					continue
				var s: float = sin(a)
				var c: float = cos(a)
				var col2: Color = bark_dk if i % 2 == 0 else bark_hi
				_lock(body, [Vector3(s * 0.47, 0.64, c * 0.44), Vector3(s * 0.445, 1.12, c * 0.42), Vector3(s * 0.40, 1.62, c * 0.38), Vector3(s * 0.35, 2.02, c * 0.33)], [0.06, 0.075, 0.07, 0.05], col2, 0.35, null, Vector3(s, 0.0, c))
				_lock(body, [Vector3(s * 0.40, 0.70, c * 0.38), Vector3(s * 0.50, 0.62, c * 0.46), Vector3(s * 0.54, 0.70, c * 0.50)], [0.10, 0.13, 0.07], bark_dk, 0.45, null, Vector3(s, 0.0, c))
			# 胸口腐洞 + 绿光眼 + 锯齿口
			_ball(body, Vector3(0.0, 1.74, 0.345), Vector3(0.235, 0.21, 0.11), _p("dark"), Vector3.ZERO, 14)
			_eyes(body, Vector3(0.0, 1.78, 0.43), 0.19, 0.062, _p("glow"), Color(0.05, 0.09, 0.04), 12.0)
			# 眉骨树皮
			_lock(body, [Vector3(-0.24, 1.87, 0.36), Vector3(0.0, 1.94, 0.42), Vector3(0.24, 1.87, 0.36)], [0.10, 0.13, 0.10], bark_hi, 0.48, null, Vector3(0, 1, 0.5))
			_lock(body, [Vector3(-0.17, 1.61, 0.40), Vector3(-0.08, 1.555, 0.43), Vector3(0.0, 1.60, 0.44), Vector3(0.08, 1.555, 0.43), Vector3(0.17, 1.61, 0.40)], [0.05, 0.06, 0.055, 0.06, 0.05], Color(0.06, 0.08, 0.05), 0.35, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_cone(body, Vector3(sx * 0.11, 1.59, 0.42), Vector3(sx * 0.11, 1.53, 0.45), 0.035, bark_hi, 5)
				_cone(body, Vector3(sx * 0.045, 1.57, 0.435), Vector3(sx * 0.045, 1.625, 0.425), 0.028, bark_hi, 5)
			# 藤蔓垂须（鼻下到腹部）
			for i in 3:
				_lock(body, [Vector3(-0.10 + 0.10 * float(i), 1.54, 0.41), Vector3(-0.12 + 0.12 * float(i), 1.36, 0.43), Vector3(-0.08 + 0.09 * float(i), 1.16, 0.44)], [0.055, 0.07, 0.025], _p("moss"), 0.4, null, Vector3(0, 0, 1))
			# 苔藓斑块 + 小蘑菇 + 腐化紫花
			for mp in [Vector3(-0.30, 2.06, 0.20), Vector3(0.34, 1.90, 0.16), Vector3(-0.36, 1.38, -0.10), Vector3(0.22, 2.20, 0.0), Vector3(-0.12, 0.96, 0.42), Vector3(0.42, 0.70, 0.22)]:
				_ball(body, mp, Vector3(0.12, 0.055, 0.11), _p("moss"), Vector3(0, 0, 12.0), 10)
			for mp2 in [Vector3(-0.30, 2.10, 0.22), Vector3(0.32, 1.94, 0.20)]:
				_limb(body, mp2, mp2 + Vector3(0.0, 0.09, 0.0), 0.03, 0.025, _p("bone"), 6)
				_ball(body, mp2 + Vector3(0.0, 0.11, 0.0), Vector3(0.085, 0.05, 0.085), _p("corrupt"), Vector3.ZERO, 8)
			for fp in [Vector3(-0.20, 2.14, 0.10), Vector3(0.24, 2.12, -0.04), Vector3(-0.36, 1.52, 0.22)]:
				_ball(body, fp, Vector3(0.05, 0.045, 0.05), _p("corrupt_hi"), Vector3.ZERO, 8)
			# 枯枝冠（主干 + 多枝 + 叶簇）
			_lock(body, [Vector3(0.0, 2.14, 0.0), Vector3(0.03, 2.36, -0.02), Vector3(-0.02, 2.56, -0.04)], [0.24, 0.16, 0.08], bark_dk, 0.62, null, Vector3(0, 0, 1))
			for br in [[-0.06, 2.36, -0.02, -0.42, 2.66, 0.02], [0.06, 2.38, -0.02, 0.44, 2.64, 0.0], [0.0, 2.50, -0.03, 0.12, 2.78, -0.06], [-0.14, 2.46, -0.02, -0.56, 2.48, -0.12], [0.16, 2.46, -0.02, 0.58, 2.44, -0.10], [-0.04, 2.40, -0.06, -0.24, 2.74, -0.24], [0.06, 2.40, -0.06, 0.28, 2.72, -0.26], [-0.02, 2.42, 0.04, -0.06, 2.74, 0.22], [0.04, 2.42, 0.04, 0.14, 2.70, 0.26]]:
				_lock(body, [Vector3(float(br[0]), float(br[1]), float(br[2])), Vector3((float(br[0]) + float(br[3])) * 0.5, (float(br[1]) + float(br[4])) * 0.5 + 0.05, (float(br[2]) + float(br[5])) * 0.5), Vector3(float(br[3]), float(br[4]), float(br[5]))], [0.12, 0.075, 0.016], bark_dk, 0.7, null, Vector3(0, 0, 1))
			for lf in [Vector3(-0.42, 2.64, 0.02), Vector3(0.44, 2.62, 0.0), Vector3(0.12, 2.76, -0.06), Vector3(-0.56, 2.47, -0.12), Vector3(0.58, 2.43, -0.10), Vector3(-0.24, 2.72, -0.24), Vector3(0.28, 2.70, -0.26)]:
				_ball(body, lf, Vector3(0.12, 0.08, 0.11), leaf_hi, Vector3(0, 0, 20.0), 10)
				_leaf(body, lf, Vector3(lf.x * 1.6, 0.55, lf.z * 1.6 + 0.3), 0.32, 0.16, leafy)
			_leaf(body, Vector3(0.0, 2.52, 0.02), Vector3(-0.5, 0.7, 0.4), 0.34, 0.17, leaf_hi)
			_leaf(body, Vector3(0.0, 2.52, -0.02), Vector3(0.5, 0.7, 0.3), 0.34, 0.17, leafy)
			# 肩部木瘤 + 手臂（枝臂 + 木槌）
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.47, 1.90, 0.0), Vector3(0.27, 0.23, 0.25), bark_hi, Vector3.ZERO, 14)
				_ball(body, Vector3(sx * 0.48, 2.00, 0.0), Vector3(0.20, 0.10, 0.19), _p("moss"), Vector3.ZERO, 12)
				_cone(body, Vector3(sx * 0.52, 1.96, 0.10), Vector3(sx * 0.72, 2.14, 0.14), 0.07, bark_dk, 7)
				_cone(body, Vector3(sx * 0.48, 1.98, -0.10), Vector3(sx * 0.62, 2.20, -0.18), 0.06, bark_dk, 7)
				# 肩/胸缠绕藤蔓
				_lock(body, [Vector3(sx * 0.24, 2.12, 0.24), Vector3(sx * 0.44, 1.98, 0.30), Vector3(sx * 0.52, 1.78, 0.22), Vector3(sx * 0.44, 1.62, 0.10)], [0.055, 0.07, 0.06, 0.03], _p("moss"), 0.45, null, Vector3(sx * 0.5, 1, 0.8))
				_leaf(body, Vector3(sx * 0.46, 1.72, 0.22), Vector3(sx * 0.7, 0.3, 0.6), 0.24, 0.14, leaf_hi)
			var al := _brute_arm(1.0, Vector3(0.47, 1.88, 0.0), bark, bark_hi, bark_hi, 0.25)
			var ar := _brute_arm(-1.0, Vector3(-0.47, 1.88, 0.0), bark, bark_hi, bark_hi, 0.25)
			for an in [al, ar]:
				var sx2: float = 1.0 if an == al else -1.0
				var hb: Vector3 = Vector3(sx2 * 0.04, -0.90, 0.21)
				for f in 3:
					var fa: float = -0.5 + 0.5 * float(f)
					_lock(an, [hb, hb + Vector3(sx2 * (0.06 + 0.12 * fa), -0.16, 0.14 + 0.10 * fa), hb + Vector3(sx2 * (0.10 + 0.20 * fa), -0.22, 0.26 + 0.14 * fa)], [0.10, 0.08, 0.025], bark_dk, 0.68, null, Vector3(0, 0, 1))
				_cone(an, hb + Vector3(-sx2 * 0.10, -0.06, 0.08), hb + Vector3(-sx2 * 0.24, 0.02, 0.16), 0.055, bark_dk, 6)
				for th in [Vector3(sx2 * 0.16, -0.34, 0.10), Vector3(sx2 * 0.13, -0.62, 0.14)]:
					_cone(an, th, th + Vector3(sx2 * 0.16, 0.08, 0.06), 0.045, _p("moss").darkened(0.25), 6)
				_torus(an, Vector3(sx2 * 0.08, -0.50, 0.10), 0.14, 0.22, _p("moss"), Vector3(20.0, 0.0, sx2 * 20.0))
				_leaf(an, Vector3(sx2 * 0.12, -0.46, 0.12), Vector3(sx2 * 0.8, 0.2, 0.5), 0.22, 0.12, leaf_hi)
			# 右臂的荆棘木槌（高举在身侧，轮廓清晰）
			var club := Node3D.new()
			club.position = Vector3(-0.04, -0.92, 0.22)
			ar.add_child(club)
			_lock(club, [Vector3(0.0, 0.02, -0.02), Vector3(-0.10, 0.48, 0.08), Vector3(-0.26, 0.98, 0.12), Vector3(-0.20, 1.36, 0.10), Vector3(-0.14, 1.58, 0.09)], [0.13, 0.21, 0.34, 0.48, 0.24], bark, 0.85, null, Vector3(0, 0, 1))
			_lock(club, [Vector3(-0.22, 1.34, 0.10), Vector3(-0.14, 1.62, 0.09)], [0.50, 0.20], bark_hi, 0.85, null, Vector3(0, 0, 1))
			for sp in [Vector3(-0.48, 1.32, 0.12), Vector3(-0.03, 1.28, 0.12), Vector3(-0.46, 1.04, 0.10), Vector3(-0.07, 1.02, 0.10), Vector3(-0.30, 0.66, 0.10), Vector3(-0.19, 1.56, 0.11), Vector3(-0.12, 0.30, 0.06)]:
				_cone(club, sp, sp + Vector3(sp.x * 0.55 - 0.02, 0.12, 0.08), 0.065, _p("moss").darkened(0.2), 6)
			_leaf(club, Vector3(-0.25, 1.02, 0.14), Vector3(-0.5, 0.7, 0.5), 0.30, 0.16, leaf_hi)
			_leaf(club, Vector3(-0.16, 0.66, 0.10), Vector3(0.5, 0.5, 0.5), 0.26, 0.14, leafy)
		2:
			# 矮人国 · 矮人守卫长：宽厚板甲 + 牛角盔 + 橙色重辫胡 + 圆盾 + 符文战锤 + 红披风
			_design_h = 2.52
			var iron := _p("iron")
			var iron_hi := _p("iron_hi")
			var iron_dk := _p("iron_dk")
			var gold := _p("gold")
			var beard := _p("beard")
			var beard_hi := _p("beard_hi")
			for sx in [-1.0, 1.0]:
				_brute_legs(sx, iron_dk, iron, 1.02, 0.25)
				_box(body, Vector3(sx * 0.31, 0.13, 0.36), Vector3(0.34, 0.18, 0.24), iron_hi, Vector3.ZERO)
				_torus(body, Vector3(sx * 0.31, 0.30, 0.05), 0.17, 0.24, gold, Vector3.ZERO, Vector3(1.0, 1.0, 0.9))
			# 鳞甲裙（两层铁片）
			_cyl(body, Vector3(0.0, 0.88, 0.0), 0.52, 0.62, 0.52, iron, Vector3.ZERO, 16)
			for row in 2:
				for i in 11:
					var a: float = TAU * (float(i) + 0.5 * float(row)) / 11.0
					var rr: float = 0.56 + 0.04 * float(row)
					_ball(body, Vector3(sin(a) * rr, 0.72 + 0.24 * float(row), cos(a) * rr * 0.80), Vector3(0.12, 0.15, 0.05), iron_hi if row == 0 else iron, Vector3.ZERO, 8)
			# 红披风（背后）
			_lock(body, [Vector3(0.0, 2.0, -0.36), Vector3(0.05, 1.50, -0.56), Vector3(-0.04, 0.80, -0.66), Vector3(0.05, 0.22, -0.68)], [0.56, 0.78, 0.82, 0.56], _p("crimson"), 0.16, null, Vector3(0, 0, -1))
			_lock(body, [Vector3(0.0, 2.0, -0.37), Vector3(0.03, 1.50, -0.575), Vector3(-0.02, 0.82, -0.675), Vector3(0.02, 0.26, -0.695)], [0.08, 0.10, 0.10, 0.06], gold, 0.2, null, Vector3(0, 0, -1))
			# 巨大桶胸 + 腹甲 + 胸甲纹章 + 毛领
			_ball(body, Vector3(0.0, 1.34, 0.0), Vector3(0.58, 0.38, 0.46), iron_dk, Vector3.ZERO, 16)
			_ball(body, Vector3(0.0, 1.72, 0.02), Vector3(0.64, 0.46, 0.48), iron, Vector3.ZERO, 18)
			_ball(body, Vector3(0.0, 1.76, 0.26), Vector3(0.42, 0.32, 0.24), iron_hi, Vector3.ZERO, 16)
			# 胸口金色矮人结纹
			_torus(body, Vector3(0.0, 1.78, 0.49), 0.09, 0.15, gold, Vector3(88.0, 0.0, 0.0))
			_box(body, Vector3(0.0, 1.70, 0.50), Vector3(0.05, 0.22, 0.03), gold, Vector3.ZERO)
			_box(body, Vector3(0.0, 1.84, 0.50), Vector3(0.22, 0.05, 0.03), gold, Vector3.ZERO)
			for rv in [Vector3(-0.34, 1.62, 0.42), Vector3(0.34, 1.62, 0.42), Vector3(-0.40, 1.90, 0.34), Vector3(0.40, 1.90, 0.34), Vector3(0.0, 1.50, 0.48)]:
				_ball(body, rv, Vector3.ONE * 0.038, gold, Vector3.ZERO, 6)
			# 宽腰带 + 大金扣
			_torus(body, Vector3(0.0, 1.24, 0.0), 0.52, 0.64, _p("leather"), Vector3.ZERO, Vector3(1.0, 1.0, 0.82))
			_box(body, Vector3(0.0, 1.24, 0.52), Vector3(0.22, 0.20, 0.06), gold, Vector3.ZERO)
			_box(body, Vector3(0.0, 1.24, 0.56), Vector3(0.10, 0.10, 0.04), iron_dk, Vector3.ZERO)
			# 灰毛皮领
			_ball(body, Vector3(0.0, 2.02, -0.10), Vector3(0.60, 0.16, 0.40), Color(0.50, 0.44, 0.38), Vector3.ZERO, 16)
			for fx in [-0.42, -0.22, 0.0, 0.22, 0.42]:
				_cone(body, Vector3(fx, 2.0, -0.32), Vector3(fx * 1.2, 1.82, -0.46), 0.12, Color(0.56, 0.50, 0.42), 7)
			# 巨大肩甲（双层 + 金缘 + 尖刺）
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.67, 1.98, 0.0), Vector3(0.36, 0.28, 0.34), iron, Vector3.ZERO, 16)
				_ball(body, Vector3(sx * 0.76, 1.86, 0.0), Vector3(0.29, 0.21, 0.29), iron_hi, Vector3.ZERO, 14)
				_torus(body, Vector3(sx * 0.68, 1.84, 0.0), 0.26, 0.37, gold, Vector3.ZERO, Vector3(1.0, 1.0, 0.94))
				_cone(body, Vector3(sx * 0.70, 2.18, 0.0), Vector3(sx * 0.82, 2.44, -0.04), 0.085, iron_hi, 7)
				_ball(body, Vector3(sx * 0.80, 1.96, 0.24), Vector3.ONE * 0.045, gold, Vector3.ZERO, 6)
			# 头 + 大鼻 + 发光眼 + 橙色重辫胡
			_ball(body, Vector3(0.0, 2.18, 0.06), Vector3(0.21, 0.21, 0.20), Color(0.86, 0.65, 0.50), Vector3.ZERO, 14)
			_ball(body, Vector3(0.0, 2.15, 0.27), Vector3(0.085, 0.08, 0.085), Color(0.90, 0.62, 0.46), Vector3.ZERO, 10)
			_eyes(body, Vector3(0.0, 2.23, 0.245), 0.16, 0.048, _p("ember"), Color(0.08, 0.04, 0.02), 14.0)
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.055, 2.29, 0.245), Vector3(sx * 0.12, 2.31, 0.21), Vector3(sx * 0.185, 2.29, 0.15)], [0.055, 0.07, 0.03], beard, 0.5, null, Vector3(0, 0, 1))
			# 三股大胡子
			for i in 3:
				var bx: float = (-0.17 if i == 0 else (0.0 if i == 1 else 0.17))
				var w: float = 0.20 if i == 1 else 0.15
				_lock(body, [Vector3(bx, 2.10, 0.20), Vector3(bx * 1.15, 1.86, 0.40), Vector3(bx * 1.25, 1.56, 0.51), Vector3(bx * 1.2, 1.28, 0.53)], [w * 0.9, w * 1.25, w * 1.15, w * 0.5], beard if i == 1 else beard_hi, 0.46, null, Vector3(0, 0, 1))
				_torus(body, Vector3(bx * 1.22, 1.56, 0.52), 0.075, 0.13, gold, Vector3(82.0, 0.0, 0.0))
				_torus(body, Vector3(bx * 1.2, 1.38, 0.535), 0.06, 0.11, gold, Vector3(82.0, 0.0, 0.0))
				_ball(body, Vector3(bx * 1.18, 1.25, 0.535), Vector3(0.06, 0.075, 0.055), beard_hi, Vector3.ZERO, 8)
			# 牛角铁盔（铁穹 + 金箍 + 护鼻 + 大弯角）
			_ball(body, Vector3(0.0, 2.35, 0.05), Vector3(0.255, 0.17, 0.25), iron_hi, Vector3.ZERO, 16, "Helm")
			_torus(body, Vector3(0.0, 2.26, 0.05), 0.21, 0.295, gold, Vector3.ZERO, Vector3(1.0, 1.0, 0.95))
			_box(body, Vector3(0.0, 2.17, 0.285), Vector3(0.06, 0.20, 0.055), iron_hi, Vector3.ZERO)
			_box(body, Vector3(0.0, 2.44, 0.05), Vector3(0.06, 0.16, 0.42), iron, Vector3.ZERO)
			_ball(body, Vector3(0.0, 2.36, 0.29), Vector3(0.048, 0.048, 0.03), gold, Vector3.ZERO, 8)
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.23, 2.37, 0.03), Vector3(sx * 0.42, 2.44, 0.02), Vector3(sx * 0.55, 2.64, 0.0), Vector3(sx * 0.46, 2.86, 0.0), Vector3(sx * 0.32, 2.96, 0.02)], [0.135, 0.12, 0.085, 0.055, 0.014], Color(0.86, 0.80, 0.66), 0.72, null, Vector3(0, 0, 1))
				_torus(body, Vector3(sx * 0.36, 2.42, 0.02), 0.09, 0.145, gold, Vector3(0.0, 0.0, sx * 78.0))
			# 左臂 + 大圆盾
			var al := _brute_arm(1.0, Vector3(0.67, 1.92, 0.0), iron_dk, iron, iron_dk, 0.25)
			var sh := Node3D.new()
			sh.position = Vector3(0.32, -0.62, 0.22)
			al.add_child(sh)
			_cyl(sh, Vector3.ZERO, 0.50, 0.54, 0.09, iron, Vector3(90.0, 0.0, 0.0), 20)
			_torus(sh, Vector3(0.0, 0.0, 0.03), 0.44, 0.56, gold, Vector3(90.0, 0.0, 0.0))
			_ball(sh, Vector3(0.0, 0.0, 0.08), Vector3(0.16, 0.16, 0.09), iron_hi, Vector3.ZERO, 12)
			_ball(sh, Vector3(0.0, 0.0, 0.15), Vector3(0.075, 0.075, 0.05), _p("ember"), Vector3.ZERO, 10)
			for i in 4:
				var a2: float = TAU * float(i) / 4.0 + 0.4
				_ball(sh, Vector3(cos(a2) * 0.30, sin(a2) * 0.30, 0.06), Vector3.ONE * 0.055, gold, Vector3.ZERO, 8)
			# 右臂 + 符文战锤
			var ar := _brute_arm(-1.0, Vector3(-0.67, 1.92, 0.0), iron_dk, iron, iron_dk, 0.25)
			var wp := Node3D.new()
			wp.position = Vector3(-0.04, -0.92, 0.22)
			wp.rotation_degrees = Vector3(0.0, 0.0, 6.0)
			ar.add_child(wp)
			_limb(wp, Vector3(0.0, -0.62, 0.0), Vector3(0.0, 0.86, 0.0), 0.06, 0.075, _p("leather"), 10)
			for gy in [-0.2, 0.2, 0.55]:
				_torus(wp, Vector3(0.0, gy, 0.0), 0.055, 0.095, gold)
			_box(wp, Vector3(0.0, 1.0, 0.0), Vector3(0.78, 0.42, 0.42), iron, Vector3.ZERO)
			_box(wp, Vector3(-0.40, 1.0, 0.0), Vector3(0.12, 0.50, 0.50), gold, Vector3.ZERO)
			_box(wp, Vector3(0.40, 1.0, 0.0), Vector3(0.12, 0.50, 0.50), gold, Vector3.ZERO)
			for zz in [0.22, -0.22]:
				_box(wp, Vector3(0.0, 1.0, zz), Vector3(0.46, 0.11, 0.03), _p("forge"), Vector3.ZERO)
				_box(wp, Vector3(0.0, 1.0, zz * 1.05), Vector3(0.24, 0.05, 0.035), _p("ember"), Vector3.ZERO)
			_cone(wp, Vector3(0.0, 1.20, 0.0), Vector3(0.0, 1.46, 0.0), 0.13, iron_hi, 7)
			_cone(wp, Vector3(0.0, 0.80, 0.0), Vector3(0.0, 0.64, 0.0), 0.10, iron_dk, 7)
		3:
			# 女巫谷 · 缝线魔像：拼布巨怪 + 纽扣眼 + 缝合线 + 大缝衣针巨剑 + 棉絮
			_design_h = 2.56
			body.scale = Vector3(1.14, 1.0, 1.08)
			var patch := _p("patch")
			var teal := _p("teal")
			var purple := _p("purple")
			var cream := Color(0.80, 0.72, 0.58)
			var thread := Color(0.16, 0.12, 0.10)
			# 大布脚 + 粗布腿
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.30, 0.14, 0.14), Vector3(0.25, 0.17, 0.34), patch if sx < 0 else teal, Vector3.ZERO, 14)
				for t in 3:
					_box(body, Vector3(sx * (0.18 + 0.10 * float(t)), 0.235, 0.40), Vector3(0.035, 0.07, 0.03), thread, Vector3.ZERO)
				_limb(body, Vector3(sx * 0.28, 0.98, 0.0), Vector3(sx * 0.30, 0.30, 0.02), 0.24, 0.22, teal if sx < 0 else patch, 12)
				_torus(body, Vector3(sx * 0.29, 0.58, 0.02), 0.17, 0.25, thread, Vector3.ZERO, Vector3(1.0, 1.0, 0.92))
				for t in 4:
					var ta: float = TAU * float(t) / 4.0 + 0.4
					_box(body, Vector3(sx * 0.29 + cos(ta) * 0.22, 0.58 + sin(ta) * 0.22 * 0.5, 0.18), Vector3(0.04, 0.055, 0.03), cream, Vector3(0, 0, 45.0))
			# 大布肚 + 补丁
			_ball(body, Vector3(0.0, 1.10, 0.0), Vector3(0.50, 0.36, 0.40), patch, Vector3.ZERO, 16)
			_ball(body, Vector3(0.16, 1.14, 0.31), Vector3(0.19, 0.16, 0.06), teal, Vector3(0, 0, 18.0), 10)
			_ball(body, Vector3(-0.22, 1.06, 0.28), Vector3(0.16, 0.18, 0.06), purple, Vector3(0, 0, -14.0), 10)
			for t in 4:
				_box(body, Vector3(0.16 + 0.12 * float(t), 1.24, 0.355), Vector3(0.03, 0.06, 0.025), cream, Vector3(0, 0, 45.0))
				_box(body, Vector3(-0.22 - 0.10 * float(t), 1.16, 0.335), Vector3(0.03, 0.06, 0.025), thread, Vector3(0, 0, 45.0))
			_torus(body, Vector3(0.0, 1.33, 0.0), 0.40, 0.50, thread, Vector3.ZERO, Vector3(1.0, 1.0, 0.82))
			# 巨大布袋躯干 + 多块拼布 + 缝合 X + 红心
			_ball(body, Vector3(0.0, 1.64, 0.0), Vector3(0.56, 0.48, 0.45), patch, Vector3.ZERO, 18)
			_ball(body, Vector3(-0.30, 1.82, 0.24), Vector3(0.26, 0.24, 0.10), teal, Vector3(0, 0, 22.0), 12)
			_ball(body, Vector3(0.30, 1.56, 0.28), Vector3(0.22, 0.20, 0.09), purple, Vector3(0, 0, -16.0), 12)
			_ball(body, Vector3(0.22, 1.94, 0.18), Vector3(0.20, 0.16, 0.09), cream, Vector3(0, 0, 10.0), 12)
			_ball(body, Vector3(0.02, 1.68, 0.41), Vector3(0.14, 0.13, 0.06), _p("crimson"), Vector3.ZERO, 12)
			# 红心缝线
			for t in 3:
				_box(body, Vector3(0.02, 1.68 + 0.07 * float(t - 1), 0.465), Vector3(0.14, 0.025, 0.02), thread, Vector3(0, 0, 25.0 if t % 2 == 0 else -25.0))
			# 大缝合 X 线（两臂之间横跨胸口的粗线）
			for t in 6:
				var tx: float = -0.38 + 0.15 * float(t)
				_box(body, Vector3(tx, 1.48 + 0.05 * float(t), 0.40 - 0.03 * absf(tx)), Vector3(0.035, 0.11, 0.03), thread, Vector3(0, 0, 48.0))
			for t in 7:
				_box(body, Vector3(-0.35 + 0.115 * float(t), 1.88, 0.37 - 0.04 * absf(-0.35 + 0.115 * float(t))), Vector3(0.035, 0.10, 0.03), cream, Vector3(0, 0, -48.0))
			# 肩部布团 + 露出的棉絮
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.58, 1.96, 0.0), Vector3(0.29, 0.24, 0.27), teal if sx < 0 else purple, Vector3.ZERO, 14)
				_torus(body, Vector3(sx * 0.56, 1.86, 0.0), 0.20, 0.30, thread, Vector3.ZERO, Vector3(1.0, 1.0, 0.92))
				for c in 3:
					_ball(body, Vector3(sx * (0.68 + 0.05 * float(c)), 2.06 + 0.04 * float(c % 2), -0.04 + 0.08 * float(c)), Vector3(0.10, 0.09, 0.09), cream, Vector3.ZERO, 8)
			# 布偶头 + 纽扣眼 + 锯齿缝线嘴 + 棉絮发
			_ball(body, Vector3(0.0, 2.28, 0.03), Vector3(0.31, 0.29, 0.28), cream, Vector3.ZERO, 18)
			# 头缝线（额头到后脑）
			_lock(body, [Vector3(0.0, 2.57, 0.03), Vector3(0.0, 2.40, 0.29), Vector3(0.0, 2.20, 0.31)], [0.035, 0.04, 0.035], thread, 0.3, null, Vector3(0, 0, 1))
			for t in 5:
				_box(body, Vector3(0.0, 2.48 - 0.055 * float(t), 0.30 + 0.01 * float(t)), Vector3(0.09, 0.025, 0.025), thread, Vector3(0, 0, 30.0 if t % 2 == 0 else -30.0))
			# 纽扣眼（粉蓝与暗红）
			for sx in [-1.0, 1.0]:
				var bc: Color = _p("cyan") if sx > 0 else _p("magenta")
				_cyl(body, Vector3(sx * 0.125, 2.33, 0.285), 0.092, 0.092, 0.045, bc, Vector3(90.0, 0.0, 0.0), 16)
				_torus(body, Vector3(sx * 0.125, 2.33, 0.305), 0.070, 0.10, bc.darkened(0.20), Vector3(90.0, 0.0, 0.0))
				for hx in [-1.0, 1.0]:
					for hy in [-1.0, 1.0]:
						_ball(body, Vector3(sx * 0.125 + hx * 0.032, 2.33 + hy * 0.032, 0.315), Vector3(0.017, 0.017, 0.012), thread, Vector3.ZERO, 6)
				_box(body, Vector3(sx * 0.125, 2.33, 0.325), Vector3(0.075, 0.018, 0.012), cream, Vector3(0, 0, 40.0 * sx))
				_box(body, Vector3(sx * 0.125, 2.33, 0.327), Vector3(0.075, 0.018, 0.012), cream, Vector3(0, 0, -40.0 * sx))
			# 锯齿嘴
			var mouth_pts: Array = []
			var mouth_w: Array = []
			for i in 7:
				mouth_pts.append(Vector3(-0.17 + 0.056 * float(i), 2.15 + (0.025 if i % 2 == 0 else -0.025), 0.295 - 0.03 * absf(-0.17 + 0.056 * float(i))))
				mouth_w.append(0.038)
			_lock(body, mouth_pts, mouth_w, thread, 0.45, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.22, 2.16, 0.23), Vector3(0.09, 0.075, 0.06), purple.lightened(0.18), Vector3(0, 0, sx * 20.0), 10)
			# 头顶棉絮
			for c in 4:
				_ball(body, Vector3(-0.12 + 0.08 * float(c), 2.60 + 0.03 * float(c % 2), -0.04 + 0.04 * float(c)), Vector3(0.105, 0.10, 0.10), cream, Vector3.ZERO, 10)
			# 手臂（拼布棉臂 + 粗缝线）
			for sx in [-1.0, 1.0]:
				var arm := _brute_arm(sx, Vector3(sx * 0.58, 1.92, 0.0), teal if sx < 0 else purple, patch, cream, 0.25, 1.15)
				for t in 3:
					_box(arm, Vector3(sx * 0.06, -0.18 - 0.10 * float(t), 0.16 + 0.02 * float(t)), Vector3(0.07, 0.028, 0.04), thread, Vector3(0, 0, 35.0 if t % 2 == 0 else -35.0))
				_torus(arm, Vector3(sx * 0.06, -0.44, 0.06), 0.17, 0.25, thread, Vector3(15.0, 0.0, 0.0))
				for t in 3:
					_ball(arm, Vector3(sx * (0.10 + 0.03 * float(t)), -0.62 - 0.05 * float(t), 0.26 + 0.05 * float(t)), Vector3(0.07, 0.07, 0.07), cream, Vector3.ZERO, 8)
				# 手背缝线
				_box(arm, Vector3(sx * 0.04, -0.92, 0.38), Vector3(0.14, 0.03, 0.02), thread, Vector3(0, 0, 30.0))
				_box(arm, Vector3(sx * 0.04, -0.92, 0.385), Vector3(0.03, 0.14, 0.02), thread, Vector3(0, 0, 30.0))
			# 右臂的巨型缝衣针（针眼在顶端，带黑线）
			var ar: Node3D = body.get_node("ArmR")
			var nd := Node3D.new()
			nd.position = Vector3(-0.04, -0.94, 0.24)
			nd.rotation_degrees = Vector3(0.0, 0.0, -7.0)
			ar.add_child(nd)
			_lock(nd, [Vector3(0.0, 1.36, 0.0), Vector3(0.0, 1.20, 0.0), Vector3(0.0, 0.40, 0.0), Vector3(0.0, -0.30, 0.0), Vector3(0.0, -0.72, 0.0)], [0.075, 0.06, 0.05, 0.045, 0.006], _p("steel_hi") if false else Color(0.70, 0.74, 0.82), 0.62, null, Vector3(0, 0, 1))
			_torus(nd, Vector3(0.0, 1.30, 0.0), 0.035, 0.075, Color(0.66, 0.70, 0.80), Vector3(90.0, 0.0, 0.0), Vector3(1.0, 1.35, 1.0))
			_limb(nd, Vector3(0.0, 1.30, 0.0), Vector3(0.16, 1.02, 0.06), 0.022, 0.016, thread, 5, false, false)
			_lock(nd, [Vector3(0.16, 1.02, 0.06), Vector3(0.22, 0.70, 0.10), Vector3(0.10, 0.40, 0.04), Vector3(0.18, 0.08, 0.08)], [0.03, 0.035, 0.035, 0.02], thread, 0.4, null, Vector3(0, 0, 1))
			# 左手边挂着的一把小剪刀/线轴（小线轴）
			var al2: Node3D = body.get_node("ArmL")
			_cyl(al2, Vector3(0.16, -0.94, 0.28), 0.08, 0.08, 0.18, _p("purple_hi"), Vector3(90.0, 0.0, 0.0), 12)
			_cyl(al2, Vector3(0.16, -0.94, 0.38), 0.10, 0.10, 0.035, _p("wood"), Vector3(90.0, 0.0, 0.0), 12)
			_cyl(al2, Vector3(0.16, -0.94, 0.18), 0.10, 0.10, 0.035, _p("wood"), Vector3(90.0, 0.0, 0.0), 12)
		4:
			# 魔王城 · 魔王近卫：黑曜重甲 + 熔核裂口 + 巨角盔 + 尖刺肩甲 + 破红披风 + 余烬巨剑
			_design_h = 2.66
			var plate := _p("plate")
			var plate_hi := _p("plate_hi")
			var dark := _p("dark")
			var horn := _p("horn")
			var crim := _p("crimson")
			var wine := _p("wine")
			var ember := _p("ember")
			var glowc := _p("glow")
			# 腿（黑甲 + 蹄足 + 膝刺）
			for sx in [-1.0, 1.0]:
				_limb(body, Vector3(sx * 0.27, 1.12, 0.0), Vector3(sx * 0.30, 0.58, 0.05), 0.27, 0.22, plate, 12)
				_ball(body, Vector3(sx * 0.30, 0.56, 0.14), Vector3(0.22, 0.19, 0.20), plate_hi, Vector3.ZERO, 12)
				_cone(body, Vector3(sx * 0.30, 0.58, 0.28), Vector3(sx * 0.30, 0.70, 0.52), 0.075, horn, 7)
				_limb(body, Vector3(sx * 0.30, 0.52, 0.04), Vector3(sx * 0.31, 0.20, 0.04), 0.22, 0.19, plate_hi, 12)
				_torus(body, Vector3(sx * 0.31, 0.34, 0.04), 0.15, 0.23, ember, Vector3(6.0, 0.0, 0.0))
				_ball(body, Vector3(sx * 0.31, 0.11, 0.13), Vector3(0.21, 0.14, 0.28), horn, Vector3.ZERO, 14)
				for t in 2:
					_cone(body, Vector3(sx * (0.23 + 0.16 * float(t)), 0.10, 0.34), Vector3(sx * (0.21 + 0.18 * float(t)), 0.04, 0.54), 0.09, _p("ash"), 6)
			# 腰甲 + 尖垂甲片 + 骷髅扣
			_ball(body, Vector3(0.0, 1.22, 0.0), Vector3(0.44, 0.32, 0.38), plate, Vector3.ZERO, 14)
			for i in 3:
				var ta: float = -0.52 + 0.52 * float(i)
				_lock(body, [Vector3(sin(ta) * 0.36, 1.20, cos(ta) * 0.36 + 0.06), Vector3(sin(ta) * 0.42, 0.94, cos(ta) * 0.42 + 0.08), Vector3(sin(ta) * 0.36, 0.68, cos(ta) * 0.36 + 0.08)], [0.17, 0.22, 0.05], plate_hi if i == 1 else plate, 0.26, null, Vector3(sin(ta), 0.0, cos(ta)))
				_cone(body, Vector3(sin(ta) * 0.37, 0.74, cos(ta) * 0.37 + 0.08), Vector3(sin(ta) * 0.35, 0.56, cos(ta) * 0.35 + 0.08), 0.05, ember, 6)
			_ball(body, Vector3(0.0, 1.24, 0.40), Vector3(0.12, 0.11, 0.08), _p("bone"), Vector3.ZERO, 12)
			_ball(body, Vector3(-0.045, 1.25, 0.47), Vector3(0.03, 0.035, 0.025), Color(0.07, 0.02, 0.02), Vector3.ZERO, 6)
			_ball(body, Vector3(0.045, 1.25, 0.47), Vector3(0.03, 0.035, 0.025), Color(0.07, 0.02, 0.02), Vector3.ZERO, 6)
			# 破红披风（双面：外暗红 + 内暗酒红）+ 下摆尖角
			_lock(body, [Vector3(0.0, 2.06, -0.38), Vector3(0.08, 1.50, -0.58), Vector3(-0.06, 0.80, -0.68), Vector3(0.05, 0.14, -0.74)], [0.62, 0.88, 0.94, 0.66], crim.darkened(0.15), 0.16, null, Vector3(0, 0, -1))
			_lock(body, [Vector3(0.0, 2.02, -0.40), Vector3(0.05, 1.46, -0.60), Vector3(-0.03, 0.82, -0.70), Vector3(0.03, 0.20, -0.76)], [0.46, 0.68, 0.72, 0.48], wine, 0.14, null, Vector3(0, 0, -1))
			for i in 4:
				var tx2: float = -0.36 + 0.24 * float(i)
				_cone(body, Vector3(tx2, 0.26, -0.74), Vector3(tx2 + 0.04, 0.02, -0.80), 0.10, wine, 5)
			# 胸甲 + 熔核裂口（暗框中发光核 + 铁栅）
			_ball(body, Vector3(0.0, 1.72, 0.0), Vector3(0.65, 0.52, 0.48), plate, Vector3.ZERO, 18)
			_ball(body, Vector3(0.0, 1.76, 0.28), Vector3(0.46, 0.37, 0.25), plate_hi, Vector3.ZERO, 16)
			# 胸口熔核：暗底 + 橙核 + 竖栅条
			_ball(body, Vector3(0.0, 1.70, 0.44), Vector3(0.20, 0.24, 0.08), Color(0.07, 0.035, 0.035), Vector3.ZERO, 14)
			_ball(body, Vector3(0.0, 1.69, 0.48), Vector3(0.12, 0.17, 0.055), ember, Vector3.ZERO, 12)
			_ball(body, Vector3(0.0, 1.67, 0.51), Vector3(0.065, 0.10, 0.035), glowc, Vector3.ZERO, 10)
			for gx in [-0.10, 0.0, 0.10]:
				_box(body, Vector3(gx, 1.70, 0.525), Vector3(0.035, 0.32, 0.035), plate, Vector3.ZERO)
			_box(body, Vector3(0.0, 1.88, 0.51), Vector3(0.42, 0.055, 0.05), plate, Vector3.ZERO)
			_box(body, Vector3(0.0, 1.52, 0.50), Vector3(0.42, 0.055, 0.05), plate, Vector3.ZERO)
			# 胸甲余烬裂纹 + 铆钉
			_lock(body, [Vector3(-0.46, 1.84, 0.30), Vector3(-0.54, 1.70, 0.25), Vector3(-0.50, 1.54, 0.22)], [0.045, 0.06, 0.03], ember, 0.25, null, Vector3(-0.7, 0, 0.7))
			_lock(body, [Vector3(0.46, 1.84, 0.30), Vector3(0.54, 1.70, 0.25), Vector3(0.50, 1.54, 0.22)], [0.045, 0.06, 0.03], ember, 0.25, null, Vector3(0.7, 0, 0.7))
			for rv in [Vector3(-0.34, 1.98, 0.30), Vector3(0.34, 1.98, 0.30), Vector3(-0.40, 1.42, 0.26), Vector3(0.40, 1.42, 0.26)]:
				_ball(body, rv, Vector3.ONE * 0.045, ember, Vector3.ZERO, 6)
			# 背脊骨刺 + 高领
			for i in 4:
				_cone(body, Vector3(0.0, 2.02 - 0.22 * float(i), -0.40 - 0.04 * float(i)), Vector3(0.0, 2.16 - 0.22 * float(i), -0.66 - 0.04 * float(i)), 0.085, horn, 7)
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.22, 2.08, -0.12), Vector3(sx * 0.30, 2.28, -0.24), Vector3(sx * 0.32, 2.50, -0.38)], [0.20, 0.15, 0.025], plate, 0.5, null, Vector3(0, 0, 1))
			# 巨大肩甲 + 尖刺 + 熔边
			for sx in [-1.0, 1.0]:
				_ball(body, Vector3(sx * 0.72, 2.06, 0.0), Vector3(0.36, 0.28, 0.34), plate_hi, Vector3.ZERO, 16)
				_ball(body, Vector3(sx * 0.82, 1.94, 0.0), Vector3(0.28, 0.20, 0.28), plate, Vector3.ZERO, 14)
				_ball(body, Vector3(sx * 0.66, 2.16, 0.0), Vector3(0.22, 0.16, 0.24), plate_hi, Vector3.ZERO, 12)
				_torus(body, Vector3(sx * 0.74, 1.90, 0.0), 0.24, 0.34, ember, Vector3.ZERO, Vector3(1.0, 1.0, 0.93))
				_cone(body, Vector3(sx * 0.80, 2.24, 0.0), Vector3(sx * 0.96, 2.54, -0.04), 0.10, horn, 7)
				_cone(body, Vector3(sx * 0.94, 2.02, 0.04), Vector3(sx * 1.16, 2.24, 0.0), 0.075, horn, 7)
				_cone(body, Vector3(sx * 0.84, 1.90, -0.14), Vector3(sx * 1.02, 2.02, -0.30), 0.065, horn, 7)
				_ball(body, Vector3(sx * 0.70, 2.16, 0.22), Vector3.ONE * 0.045, ember, Vector3.ZERO, 6)
			# 头：黑甲头盔 + 骷髅颌 + 燃烧眼 + 双层巨角 + 冠刺
			_ball(body, Vector3(0.0, 2.42, 0.04), Vector3(0.21, 0.22, 0.20), horn, Vector3.ZERO, 16, "Head")
			_ball(body, Vector3(0.0, 2.42, 0.19), Vector3(0.17, 0.15, 0.08), plate_hi, Vector3.ZERO, 12)
			_lock(body, [Vector3(-0.11, 2.33, 0.20), Vector3(0.0, 2.30, 0.25), Vector3(0.11, 2.33, 0.20)], [0.055, 0.07, 0.055], _p("bone"), 0.4, null, Vector3(0, 0, 1))
			for sx in [-1.0, 1.0]:
				_cone(body, Vector3(sx * 0.075, 2.32, 0.235), Vector3(sx * 0.075, 2.37, 0.245), 0.028, _p("bone"), 6)
				_cone(body, Vector3(sx * 0.04, 2.30, 0.245), Vector3(sx * 0.04, 2.26, 0.25), 0.024, _p("bone"), 6)
			_eyes(body, Vector3(0.0, 2.45, 0.24), 0.165, 0.058, glowc, Color(0.16, 0.02, 0.02), 18.0)
			# 主巨角（两侧向上向外再内弯）
			for sx in [-1.0, 1.0]:
				_lock(body, [Vector3(sx * 0.14, 2.54, 0.0), Vector3(sx * 0.32, 2.64, -0.02), Vector3(sx * 0.48, 2.82, -0.04), Vector3(sx * 0.52, 3.04, -0.02), Vector3(sx * 0.42, 3.20, 0.02)], [0.16, 0.145, 0.115, 0.075, 0.018], horn, 0.76, null, Vector3(0, 0, 1))
				_lock(body, [Vector3(sx * 0.15, 2.46, 0.08), Vector3(sx * 0.30, 2.48, 0.16), Vector3(sx * 0.42, 2.58, 0.22), Vector3(sx * 0.46, 2.74, 0.24)], [0.115, 0.10, 0.065, 0.016], horn, 0.76, null, Vector3(0, 0, 1))
				_torus(body, Vector3(sx * 0.36, 2.69, -0.02), 0.07, 0.125, ember, Vector3(0.0, 0.0, sx * 62.0))
				_torus(body, Vector3(sx * 0.36, 2.52, 0.19), 0.055, 0.10, ember, Vector3(0.0, 0.0, sx * 68.0))
			# 头顶冠刺（三根竖刺）
			for i in 3:
				var cx: float = -0.10 + 0.10 * float(i)
				_cone(body, Vector3(cx, 2.60, 0.03), Vector3(cx * 1.4, 2.86 + 0.08 * float(i == 1), -0.02), 0.07, ember if i == 1 else horn, 7)
			_ball(body, Vector3(0.0, 2.99, -0.03), Vector3(0.065, 0.09, 0.065), ember, Vector3.ZERO, 8)
			# 手臂（重甲 + 爪）
			var al := _brute_arm(1.0, Vector3(0.70, 2.02, 0.0), plate, plate_hi, plate, 0.26)
			var ar := _brute_arm(-1.0, Vector3(-0.70, 2.02, 0.0), plate, plate_hi, plate, 0.26)
			for an in [al, ar]:
				var sx3: float = 1.0 if an == al else -1.0
				for t in 2:
					_cone(an, Vector3(sx3 * (0.10 + 0.12 * float(t)), -0.44 + 0.14 * float(t), -0.10), Vector3(sx3 * (0.26 + 0.14 * float(t)), -0.34 + 0.20 * float(t), -0.22), 0.065, horn, 7)
				_torus(an, Vector3(sx3 * 0.06, -0.62, 0.14), 0.16, 0.25, ember, Vector3(15.0, 0.0, 0.0), Vector3(1.0, 1.0, 0.9))
				_lock(an, [Vector3(sx3 * 0.10, -0.52, 0.10), Vector3(sx3 * 0.18, -0.66, 0.16), Vector3(sx3 * 0.14, -0.80, 0.18)], [0.035, 0.045, 0.022], ember, 0.25, null, Vector3(sx3 * 0.6, 0, 0.8))
				var hc: Vector3 = Vector3(sx3 * 0.04, -0.92, 0.22)
				for c in 3:
					var ca: float = -0.55 + 0.55 * float(c)
					_lock(an, [hc + Vector3(sx3 * ca * 0.16, -0.02, 0.08), hc + Vector3(sx3 * ca * 0.20, -0.16, 0.20), hc + Vector3(sx3 * ca * 0.17, -0.28, 0.32)], [0.10, 0.075, 0.015], _p("bone"), 0.68, null, Vector3(0, 0, 1))
			# 左手托一团魔火
			_ball(al, Vector3(0.10, -1.02, 0.46), Vector3(0.10, 0.13, 0.10), ember, Vector3.ZERO, 12)
			_cone(al, Vector3(0.10, -0.98, 0.46), Vector3(0.12, -0.70, 0.48), 0.075, glowc, 7)
			# 右手余烬巨剑
			var sw := Node3D.new()
			sw.position = Vector3(-0.34, -0.94, 0.32)
			sw.rotation_degrees = Vector3(0.0, 0.0, -14.0)
			ar.add_child(sw)
			_limb(sw, Vector3(0.0, -0.30, 0.0), Vector3(0.0, 0.18, 0.0), 0.06, 0.065, dark, 10)
			_ball(sw, Vector3(0.0, -0.34, 0.0), Vector3(0.09, 0.09, 0.09), ember, Vector3.ZERO, 10)
			_box(sw, Vector3(0.0, 0.20, 0.0), Vector3(0.58, 0.11, 0.16), horn, Vector3.ZERO)
			_cone(sw, Vector3(0.26, 0.20, 0.0), Vector3(0.44, 0.32, 0.0), 0.07, ember, 6)
			_cone(sw, Vector3(-0.26, 0.20, 0.0), Vector3(-0.44, 0.32, 0.0), 0.07, ember, 6)
			# 宽刃（深色剑身 + 余烬中脊 + 亮刃口）
			_lock(sw, [Vector3(0.0, 0.26, 0.0), Vector3(0.02, 0.70, 0.0), Vector3(-0.02, 1.16, 0.0), Vector3(0.0, 1.46, 0.0)], [0.20, 0.26, 0.24, 0.02], Color(0.56, 0.35, 0.34), 0.30, null, Vector3(0, 0, 1))
			_lock(sw, [Vector3(0.0, 0.26, 0.105), Vector3(0.01, 0.70, 0.105), Vector3(-0.01, 1.14, 0.105), Vector3(0.0, 1.40, 0.105)], [0.06, 0.085, 0.075, 0.012], ember, 0.24, null, Vector3(0, 0, 1))
			_lock(sw, [Vector3(0.0, 0.42, 0.155), Vector3(0.01, 0.78, 0.155), Vector3(-0.01, 1.06, 0.155)], [0.028, 0.04, 0.02], glowc, 0.22, null, Vector3(0, 0, 1))
			for ny in [0.50, 0.86, 1.20]:
				_cone(sw, Vector3(0.13, ny, 0.0), Vector3(0.30, ny + 0.10, 0.0), 0.065, horn, 6)
				_cone(sw, Vector3(-0.13, ny, 0.0), Vector3(-0.30, ny + 0.10, 0.0), 0.065, horn, 6)
			_ball(sw, Vector3(0.0, 0.36, 0.10), Vector3(0.09, 0.09, 0.06), ember, Vector3.ZERO, 10)


# ================================================================ 4. 大 BOSS（第 2~5 层专属造型；第 1 层王都沿用黑甲堕落骑士）

func _boss_treant() -> void:
	# 精灵之森 · 腐化古树妖：巨树干 + 腐绿熔核 + 枯枝冠 + 荆棘根臂 + 毒菇
	_design_h = 3.62
	var bark := _p("bark")
	var bark_hi := _p("bark_hi")
	var bark_dk := _p("bark_dk")
	var leafy := _p("leaf")
	var leaf_hi := _p("leaf_hi")
	var moss := _p("moss")
	var glowc := _p("glow")
	var corrupt := _p("corrupt")
	var corrupt_hi := _p("corrupt_hi")
	# 根足（6 条巨根向外扎地）
	_ball(body, Vector3(0.0, 0.42, 0.0), Vector3(1.02, 0.52, 0.92), bark_dk, Vector3.ZERO, 18)
	for i in 6:
		var a: float = TAU * float(i) / 6.0 + 0.35
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		_limb(body, dir * 0.55 + Vector3(0.0, 0.78, 0.0), dir * 1.32 + Vector3(0.0, 0.10, 0.0), 0.34, 0.20, bark, 12)
		_limb(body, dir * 1.10 + Vector3(0.0, 0.26, 0.0), dir * 1.10 + Vector3(dir.z * 0.30, 0.06, -dir.x * 0.30), 0.18, 0.10, bark_dk, 10)
		_limb(body, dir * 1.10 + Vector3(0.0, 0.26, 0.0), dir * 1.10 + Vector3(-dir.z * 0.30, 0.06, dir.x * 0.30), 0.18, 0.10, bark_dk, 10)
	# 巨树干（下粗上收）
	_limb(body, Vector3(0.0, 0.60, 0.0), Vector3(0.0, 1.50, 0.0), 0.88, 0.76, bark, 20)
	_limb(body, Vector3(0.0, 1.45, 0.0), Vector3(0.0, 2.70, 0.0), 0.75, 0.63, bark, 20)
	_limb(body, Vector3(0.0, 2.65, 0.0), Vector3(0.0, 3.02, 0.0), 0.62, 0.46, bark_hi, 18)
	# 树皮纵脊（避开正面五官区）
	for i in 12:
		var a2: float = TAU * float(i) / 12.0 + 0.13
		var s: float = sin(a2)
		var c: float = cos(a2)
		if absf(s) < 0.48 and c > 0.0:
			continue
		var colr: Color = bark_dk if i % 2 == 0 else bark_hi
		_lock(body, [Vector3(s * 0.86, 0.74, c * 0.80), Vector3(s * 0.79, 1.44, c * 0.73), Vector3(s * 0.66, 2.20, c * 0.62), Vector3(s * 0.58, 2.90, c * 0.54)], [0.11, 0.14, 0.12, 0.07], colr, 0.36, null, Vector3(s, 0.0, c))
		_lock(body, [Vector3(s * 0.78, 0.98, c * 0.72), Vector3(s * 0.92, 0.86, c * 0.84), Vector3(s * 0.98, 0.98, c * 0.88)], [0.16, 0.20, 0.10], bark_dk, 0.45, null, Vector3(s, 0.0, c))
	# 腹部腐化洞窟（暗洞 + 发光腐核 + 树皮肋骨）
	_ball(body, Vector3(0.0, 1.88, 0.56), Vector3(0.46, 0.50, 0.24), _p("dark"), Vector3.ZERO, 16)
	_ball(body, Vector3(0.0, 1.88, 0.68), Vector3(0.26, 0.31, 0.14), Color(0.24, 0.62, 0.22), Vector3.ZERO, 14)
	_ball(body, Vector3(0.0, 1.88, 0.74), Vector3(0.14, 0.18, 0.08), Color(0.62, 1.0, 0.50), Vector3.ZERO, 12)
	for cp in [Vector3(-0.16, 2.04, 0.72), Vector3(0.18, 1.76, 0.72), Vector3(0.10, 2.08, 0.70), Vector3(-0.18, 1.72, 0.70)]:
		_ball(body, cp, Vector3(0.075, 0.08, 0.06), corrupt_hi, Vector3.ZERO, 8)
	for rb in [[-0.42, 2.24, 0.58, -0.34, 2.02, 0.70, -0.26, 1.70, 0.70], [0.42, 2.24, 0.58, 0.34, 2.02, 0.70, 0.26, 1.70, 0.70], [-0.32, 1.44, 0.64, 0.0, 1.40, 0.72, 0.32, 1.44, 0.64]]:
		_lock(body, [Vector3(float(rb[0]), float(rb[1]), float(rb[2])), Vector3(float(rb[3]), float(rb[4]), float(rb[5])), Vector3(float(rb[6]), float(rb[7]), float(rb[8]))], [0.13, 0.16, 0.11], bark_hi, 0.5, null, Vector3(0, 0, 1))
	# 面孔：暗眼窝 + 发光绿眼 + 树皮浓眉 + 锯齿巨口
	for sx in [-1.0, 1.0]:
		_ball(body, Vector3(sx * 0.21, 2.58, 0.55), Vector3(0.16, 0.13, 0.09), _p("dark"), Vector3(0, 0, sx * 14.0), 12)
		_ball(body, Vector3(sx * 0.21, 2.58, 0.63), Vector3(0.082, 0.070, 0.045), glowc, Vector3(0, 0, sx * 14.0), 12)
		_ball(body, Vector3(sx * 0.21, 2.58, 0.665), Vector3(0.026, 0.056, 0.020), Color(0.05, 0.08, 0.04), Vector3(0, 0, sx * 14.0), 8)
		_lock(body, [Vector3(sx * 0.06, 2.72, 0.62), Vector3(sx * 0.22, 2.76, 0.60), Vector3(sx * 0.38, 2.68, 0.50)], [0.11, 0.13, 0.07], bark_hi, 0.52, null, Vector3(0, 1, 0.4))
	_lock(body, [Vector3(-0.20, 2.78, 0.60), Vector3(0.0, 2.84, 0.64), Vector3(0.20, 2.78, 0.60)], [0.09, 0.11, 0.09], bark_dk, 0.5, null, Vector3(0, 1, 0.4))
	# 锯齿巨口（暗腔 + 上下木牙）
	_lock(body, [Vector3(-0.30, 2.32, 0.64), Vector3(-0.15, 2.27, 0.70), Vector3(0.0, 2.31, 0.72), Vector3(0.15, 2.27, 0.70), Vector3(0.30, 2.32, 0.64)], [0.09, 0.12, 0.11, 0.12, 0.09], Color(0.055, 0.075, 0.05), 0.42, null, Vector3(0, 0, 1))
	for i in 5:
		var tx: float = -0.22 + 0.11 * float(i)
		_cone(body, Vector3(tx, 2.345, 0.68), Vector3(tx, 2.25, 0.71), 0.048, bark_hi, 6)
		_cone(body, Vector3(tx * 0.82, 2.265, 0.69), Vector3(tx * 0.82, 2.345, 0.68), 0.040, bark, 6)
	# 苔藓 / 毒菇 / 腐化花团（树身各处）
	for mp in [Vector3(-0.55, 2.92, 0.22), Vector3(0.56, 2.72, 0.12), Vector3(-0.66, 1.52, -0.10), Vector3(0.52, 1.20, 0.42), Vector3(-0.32, 0.92, 0.68), Vector3(0.72, 1.72, 0.18)]:
		_ball(body, mp, Vector3(0.24, 0.10, 0.21), moss, Vector3(0, 0, 14.0), 12)
	for msh in [[Vector3(-0.40, 2.98, 0.24), 0.17, "corrupt"], [Vector3(0.44, 2.86, 0.18), 0.14, "corrupt_hi"], [Vector3(0.56, 1.36, 0.40), 0.12, "glow"], [Vector3(-0.52, 1.06, 0.50), 0.15, "corrupt"], [Vector3(0.20, 3.05, -0.02), 0.12, "glow"]]:
		_limb(body, msh[0], (msh[0] as Vector3) + Vector3(0.0, 0.13, 0.0), 0.045, 0.036, _p("bone"), 7)
		_ball(body, (msh[0] as Vector3) + Vector3(0.0, 0.16, 0.0), Vector3(float(msh[1]), float(msh[1]) * 0.55, float(msh[1])), _p(String(msh[2])), Vector3.ZERO, 10)
	# 枯枝巨冠（多根粗枝 + 断口 + 叶簇 + 垂藤）
	var crown_br: Array = [[0.0, 2.95, 0.0, -0.16, 3.30, -0.04, -0.10, 3.62, 0.0], [0.0, 2.95, -0.06, 0.30, 3.36, -0.08, 0.42, 3.58, -0.02], [0.04, 2.92, 0.0, 0.56, 3.24, 0.02, 0.78, 3.38, 0.06], [-0.04, 2.92, 0.0, -0.50, 3.26, 0.04, -0.74, 3.42, 0.08], [0.0, 2.88, -0.10, -0.34, 3.20, -0.34, -0.46, 3.46, -0.48], [0.0, 2.88, -0.10, 0.36, 3.18, -0.36, 0.52, 3.40, -0.50], [-0.10, 2.90, 0.06, -0.30, 3.12, 0.36, -0.34, 3.24, 0.54], [0.14, 2.90, 0.06, 0.34, 3.10, 0.34, 0.42, 3.22, 0.50]]
	for cb in crown_br:
		_lock(body, [Vector3(float(cb[0]), float(cb[1]), float(cb[2])), Vector3(float(cb[3]), float(cb[4]), float(cb[5])), Vector3(float(cb[6]), float(cb[7]), float(cb[8]))], [0.24, 0.17, 0.02], bark_dk, 0.7, null, Vector3(0, 0, 1))
	for lf in [[-0.10, 3.60, 0.0, "leaf_hi"], [0.42, 3.56, -0.02, "leaf"], [0.80, 3.36, 0.06, "leaf_hi"], [-0.76, 3.40, 0.08, "leaf"], [-0.48, 3.44, -0.48, "leaf"], [0.54, 3.38, -0.50, "corrupt_hi"], [-0.34, 3.22, 0.54, "corrupt_hi"], [0.42, 3.20, 0.50, "leaf_hi"]]:
		var lp: Vector3 = Vector3(float(lf[0]), float(lf[1]), float(lf[2]))
		_ball(body, lp, Vector3(0.23, 0.15, 0.21), _p(String(lf[3])), Vector3(0, 0, 20.0), 12)
		_leaf(body, lp, Vector3(lp.x * 1.4, 0.5, lp.z * 1.4), 0.38, 0.20, leaf_hi if String(lf[3]) == "leaf" else leafy)
	# 垂藤（从枝冠垂下，带发光毒囊）
	for vb in [[-0.66, 3.30, 0.10, -0.74, 2.60, 0.16, -0.68, 2.10, 0.12], [0.70, 3.28, 0.04, 0.80, 2.48, 0.10, 0.74, 1.86, 0.08], [-0.38, 3.30, -0.42, -0.40, 2.70, -0.50, -0.34, 2.20, -0.46]]:
		_lock(body, [Vector3(float(vb[0]), float(vb[1]), float(vb[2])), Vector3(float(vb[3]), float(vb[4]), float(vb[5])), Vector3(float(vb[6]), float(vb[7]), float(vb[8]))], [0.07, 0.06, 0.02], moss, 0.45, null, Vector3(0, 0, 1))
		_ball(body, Vector3(float(vb[6]), float(vb[7]) - 0.03, float(vb[8]) + 0.04), Vector3(0.075, 0.10, 0.075), glowc, Vector3.ZERO, 8)
	# 肩部巨瘤 + 手臂（荆棘根臂 + 巨木槌）
	for sx in [-1.0, 1.0]:
		_ball(body, Vector3(sx * 0.78, 2.46, 0.0), Vector3(0.40, 0.35, 0.37), bark_hi, Vector3.ZERO, 16)
		_ball(body, Vector3(sx * 0.80, 2.62, 0.0), Vector3(0.30, 0.13, 0.28), moss, Vector3.ZERO, 14)
		_cone(body, Vector3(sx * 0.86, 2.54, 0.14), Vector3(sx * 1.12, 2.82, 0.18), 0.10, bark_dk, 7)
		_cone(body, Vector3(sx * 0.84, 2.54, -0.14), Vector3(sx * 1.04, 2.84, -0.24), 0.09, bark_dk, 7)
		_lock(body, [Vector3(sx * 0.40, 3.02, 0.22), Vector3(sx * 0.68, 2.80, 0.34), Vector3(sx * 0.80, 2.50, 0.32), Vector3(sx * 0.68, 2.22, 0.22)], [0.10, 0.12, 0.10, 0.045], moss, 0.45, null, Vector3(sx * 0.6, 0.8, 0.8))
	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(-0.78, 2.44, 0.0)
	body.add_child(arm_r)
	_arm_nodes.append(arm_r)
	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(0.78, 2.44, 0.0)
	body.add_child(arm_l)
	_arm_nodes.append(arm_l)
	for an in [arm_l, arm_r]:
		var sx2: float = 1.0 if an == arm_l else -1.0
		_limb(an, Vector3.ZERO, Vector3(sx2 * 0.20, -0.60, 0.08), 0.36, 0.31, bark, 14)
		_ball(an, Vector3(sx2 * 0.20, -0.60, 0.08), Vector3(0.32, 0.29, 0.31), bark_hi, Vector3.ZERO, 14)
		_limb(an, Vector3(sx2 * 0.20, -0.60, 0.08), Vector3(sx2 * 0.10, -1.16, 0.26), 0.30, 0.26, bark, 14)
		_torus(an, Vector3(sx2 * 0.16, -0.82, 0.16), 0.22, 0.33, moss, Vector3(24.0, 0.0, sx2 * 20.0))
		_leaf(an, Vector3(sx2 * 0.26, -0.78, 0.20), Vector3(sx2 * 0.9, 0.2, 0.4), 0.34, 0.18, leaf_hi)
		for th in [Vector3(sx2 * 0.34, -0.50, 0.12), Vector3(sx2 * 0.34, -0.96, 0.20), Vector3(sx2 * 0.26, -1.12, 0.04)]:
			_cone(an, th, th + Vector3(sx2 * 0.22, 0.10, 0.10), 0.065, bark_dk, 6)
		var hc: Vector3 = Vector3(sx2 * 0.10, -1.18, 0.28)
		for f in 4:
			var fa: float = -0.75 + 0.50 * float(f)
			_lock(an, [hc, hc + Vector3(sx2 * (0.14 + 0.22 * fa), -0.20, 0.22 + 0.12 * fa), hc + Vector3(sx2 * (0.20 + 0.36 * fa), -0.36, 0.42 + 0.18 * fa)], [0.15, 0.11, 0.025], bark_dk, 0.68, null, Vector3(0, 0, 1))
		_limb(an, hc + Vector3(0.0, 0.10, 0.0), hc + Vector3(sx2 * 0.36, 0.34, 0.20), 0.10, 0.04, bark_hi, 8)
	# 右臂巨型枯木槌（带荆棘与腐化花）
	var club := Node3D.new()
	club.position = Vector3(-0.10, -1.20, 0.30)
	arm_r.add_child(club)
	_lock(club, [Vector3(0.0, -0.30, -0.16), Vector3(0.0, 0.10, 0.06), Vector3(0.0, 0.56, 0.30), Vector3(0.0, 1.06, 0.42), Vector3(0.0, 1.36, 0.46)], [0.16, 0.22, 0.36, 0.46, 0.24], bark, 0.86, null, Vector3(0, 0, 1))
	for sp in [Vector3(-0.34, 1.02, 0.42), Vector3(0.34, 1.02, 0.42), Vector3(-0.30, 0.70, 0.32), Vector3(0.30, 0.70, 0.32), Vector3(-0.26, 1.26, 0.44), Vector3(0.26, 1.26, 0.44), Vector3(0.0, 1.44, 0.48)]:
		_cone(club, sp, sp + Vector3(sp.x * 0.9, 0.16, 0.08), 0.075, bark_dk, 7)
	_ball(club, Vector3(0.16, 1.14, 0.44), Vector3(0.16, 0.12, 0.16), corrupt, Vector3.ZERO, 10)
	_ball(club, Vector3(-0.16, 0.86, 0.40), Vector3(0.14, 0.11, 0.14), moss, Vector3.ZERO, 10)
	_leaf(club, Vector3(0.0, 1.22, 0.46), Vector3(0.5, 0.6, 0.5), 0.34, 0.18, leaf_hi)


func _boss_golem() -> void:
	# 矮人国 · 熔炉巨像：铆钉铁板巨躯 + 胸口炉栅火光 + 烟囱 + 铁砧巨拳 + 熔岩裂纹
	_design_h = 3.72
	var iron := _p("iron")
	var iron_hi := _p("iron_hi")
	var iron_dk := _p("iron_dk")
	var forge := _p("forge")
	var ember := _p("ember")
	var gold := _p("gold")
	var dark := _p("dark")
	# 巨柱腿 + 方铁靴
	for sx in [-1.0, 1.0]:
		_limb(body, Vector3(sx * 0.46, 1.62, 0.0), Vector3(sx * 0.50, 0.90, 0.04), 0.42, 0.35, iron_dk, 14)
		_ball(body, Vector3(sx * 0.50, 0.88, 0.16), Vector3(0.34, 0.28, 0.30), iron_hi, Vector3.ZERO, 14)
		_cone(body, Vector3(sx * 0.50, 0.90, 0.38), Vector3(sx * 0.50, 1.08, 0.62), 0.10, iron_dk, 7)
		_limb(body, Vector3(sx * 0.50, 0.84, 0.04), Vector3(sx * 0.52, 0.28, 0.05), 0.37, 0.33, iron, 14)
		_torus(body, Vector3(sx * 0.52, 0.56, 0.05), 0.27, 0.38, gold, Vector3.ZERO, Vector3(1.0, 1.0, 0.92))
		_box(body, Vector3(sx * 0.52, 0.15, 0.18), Vector3(0.70, 0.30, 0.94), iron_dk, Vector3.ZERO)
		_box(body, Vector3(sx * 0.52, 0.26, 0.60), Vector3(0.60, 0.14, 0.16), iron_hi, Vector3.ZERO)
		_cyl(body, Vector3(sx * 0.52, 0.62, -0.34), 0.09, 0.09, 0.72, iron_hi, Vector3.ZERO, 10)
		for rv in [Vector3(sx * 0.52 - 0.28, 0.15, 0.60), Vector3(sx * 0.52 + 0.28, 0.15, 0.60), Vector3(sx * 0.52, 0.34, 0.64)]:
			_ball(body, rv, Vector3.ONE * 0.055, gold, Vector3.ZERO, 6)
	# 骨盆 + 齿轮腰 + 前垂铁裙
	_ball(body, Vector3(0.0, 1.72, 0.0), Vector3(0.72, 0.42, 0.55), iron_dk, Vector3.ZERO, 16)
	_torus(body, Vector3(0.0, 1.92, 0.0), 0.50, 0.74, iron_hi, Vector3.ZERO, Vector3(1.0, 1.0, 0.78))
	for i in 10:
		var ga: float = TAU * float(i) / 10.0
		_box(body, Vector3(sin(ga) * 0.74, 1.92, cos(ga) * 0.58), Vector3(0.16, 0.14, 0.12), iron if i % 2 == 0 else gold, Vector3(0.0, ga, 0.0))
	_lock(body, [Vector3(0.0, 1.84, 0.52), Vector3(0.0, 1.40, 0.64), Vector3(0.0, 0.94, 0.66)], [0.34, 0.40, 0.34], iron, 0.22, null, Vector3(0, 0, 1))
	_lock(body, [Vector3(0.0, 1.84, 0.54), Vector3(0.0, 1.40, 0.66), Vector3(0.0, 0.98, 0.68)], [0.10, 0.13, 0.09], forge, 0.2, null, Vector3(0, 0, 1))
	for sy in [1.66, 1.42, 1.18]:
		_box(body, Vector3(0.0, sy, 0.66), Vector3(0.44, 0.055, 0.04), gold, Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		_lock(body, [Vector3(sx * 0.46, 1.86, 0.28), Vector3(sx * 0.64, 1.54, 0.34), Vector3(sx * 0.60, 1.20, 0.34)], [0.24, 0.30, 0.26], iron_hi, 0.24, null, Vector3(sx * 0.8, 0.0, 0.6))
	# 熔炉巨躯（圆铁炉身 + 上胸板）
	_ball(body, Vector3(0.0, 2.44, 0.0), Vector3(0.96, 0.86, 0.74), iron, Vector3.ZERO, 20)
	_ball(body, Vector3(0.0, 2.86, 0.20), Vector3(0.86, 0.46, 0.56), iron_hi, Vector3.ZERO, 18)
	_ball(body, Vector3(0.0, 2.02, 0.16), Vector3(0.80, 0.38, 0.62), iron_dk, Vector3.ZERO, 18)
	for sy2 in [2.46, 2.10]:
		_lock(body, [Vector3(-0.80, sy2, 0.34), Vector3(-0.42, sy2 - 0.06, 0.64), Vector3(0.0, sy2 - 0.08, 0.74), Vector3(0.42, sy2 - 0.06, 0.64), Vector3(0.80, sy2, 0.34)], [0.075, 0.09, 0.09, 0.09, 0.075], iron_dk, 0.3, null, Vector3(0, 0, 1))
	for sx in [-1.0, 0.0, 1.0]:
		for ry in [2.96, 2.72, 2.26, 1.98]:
			_ball(body, Vector3(sx * 0.62, ry, 0.52 + 0.12 * (1.0 - absf(sx))), Vector3.ONE * 0.055, gold, Vector3.ZERO, 6)
	# 胸口大炉口（暗拱 + 橙火 + 亮核 + 铁栅 + 铁拱框）
	_ball(body, Vector3(0.0, 2.30, 0.62), Vector3(0.50, 0.46, 0.18), dark, Vector3.ZERO, 18)
	_ball(body, Vector3(0.0, 2.28, 0.72), Vector3(0.38, 0.34, 0.14), forge, Vector3.ZERO, 16)
	_ball(body, Vector3(0.0, 2.24, 0.78), Vector3(0.22, 0.20, 0.09), ember, Vector3.ZERO, 12)
	_ball(body, Vector3(0.0, 2.20, 0.82), Vector3(0.10, 0.10, 0.06), Color(1.0, 0.92, 0.62), Vector3.ZERO, 10)
	for i in 5:
		var gx: float = -0.32 + 0.16 * float(i)
		_box(body, Vector3(gx, 2.30, 0.84), Vector3(0.065, 0.68, 0.07), iron_dk, Vector3.ZERO)
	_box(body, Vector3(0.0, 2.30, 0.85), Vector3(0.86, 0.065, 0.08), iron_dk, Vector3.ZERO)
	_lock(body, [Vector3(-0.62, 2.34, 0.62), Vector3(-0.54, 2.62, 0.64), Vector3(0.0, 2.80, 0.68), Vector3(0.54, 2.62, 0.64), Vector3(0.62, 2.34, 0.62)], [0.12, 0.14, 0.15, 0.14, 0.12], iron_hi, 0.36, null, Vector3(0, 0, 1))
	_lock(body, [Vector3(-0.60, 2.34, 0.63), Vector3(-0.52, 1.98, 0.64)], [0.12, 0.11], iron_hi, 0.42, null, Vector3(0, 0, 1))
	_lock(body, [Vector3(0.60, 2.34, 0.63), Vector3(0.52, 1.98, 0.64)], [0.12, 0.11], iron_hi, 0.42, null, Vector3(0, 0, 1))
	for ang in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		_ball(body, Vector3(sin(ang) * 0.60, 2.72 - 0.10 * absf(ang), 0.69), Vector3.ONE * 0.05, gold, Vector3.ZERO, 6)
	# 熔岩裂纹
	_lock(body, [Vector3(-0.50, 2.40, 0.54), Vector3(-0.68, 2.16, 0.42), Vector3(-0.72, 1.94, 0.34)], [0.06, 0.085, 0.04], forge, 0.26, null, Vector3(-0.7, 0.0, 0.7))
	_lock(body, [Vector3(0.50, 2.40, 0.54), Vector3(0.68, 2.16, 0.42), Vector3(0.72, 1.94, 0.34)], [0.06, 0.085, 0.04], forge, 0.26, null, Vector3(0.7, 0.0, 0.7))
	_lock(body, [Vector3(-0.12, 1.98, 0.70), Vector3(-0.20, 1.80, 0.62), Vector3(-0.10, 1.66, 0.56)], [0.055, 0.075, 0.035], ember, 0.26, null, Vector3(0.0, 0.0, 1.0))
	_lock(body, [Vector3(0.18, 2.94, 0.56), Vector3(0.34, 2.80, 0.64), Vector3(0.42, 2.62, 0.58)], [0.05, 0.07, 0.035], forge, 0.26, null, Vector3(0.5, 0.0, 0.9))
	# 背烟囱 + 烟口火光
	for sx in [-1.0, 1.0]:
		_limb(body, Vector3(sx * 0.46, 2.94, -0.38), Vector3(sx * 0.50, 3.54, -0.44), 0.15, 0.13, iron_dk, 12)
		_torus(body, Vector3(sx * 0.50, 3.40, -0.43), 0.10, 0.17, gold)
		_torus(body, Vector3(sx * 0.48, 3.14, -0.40), 0.14, 0.21, iron_hi)
		_ball(body, Vector3(sx * 0.50, 3.56, -0.44), Vector3(0.12, 0.05, 0.12), ember, Vector3.ZERO, 10)
	# 头：矮炉罩 + 发光眼缝 + 格栅嘴 + 顶烟囱
	_ball(body, Vector3(0.0, 3.30, 0.10), Vector3(0.40, 0.30, 0.38), iron_hi, Vector3.ZERO, 18, "Head")
	_box(body, Vector3(0.0, 3.26, 0.40), Vector3(0.50, 0.26, 0.18), iron, Vector3.ZERO)
	_box(body, Vector3(0.0, 3.36, 0.50), Vector3(0.42, 0.07, 0.05), gold, Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		_box(body, Vector3(sx * 0.13, 3.30, 0.495), Vector3(0.14, 0.065, 0.04), forge, Vector3(0.0, 0.0, sx * 10.0))
		_box(body, Vector3(sx * 0.13, 3.30, 0.505), Vector3(0.075, 0.035, 0.04), ember, Vector3(0.0, 0.0, sx * 10.0))
		_torus(body, Vector3(sx * 0.40, 3.28, 0.12), 0.09, 0.15, gold, Vector3(0.0, 0.0, 90.0))
	_box(body, Vector3(0.0, 3.16, 0.485), Vector3(0.30, 0.12, 0.04), dark, Vector3.ZERO)
	for i in 3:
		_box(body, Vector3(-0.09 + 0.09 * float(i), 3.16, 0.50), Vector3(0.028, 0.12, 0.03), forge, Vector3.ZERO)
	_limb(body, Vector3(0.0, 3.52, -0.02), Vector3(0.0, 3.68, -0.04), 0.12, 0.10, iron_dk, 12)
	_torus(body, Vector3(0.0, 3.62, -0.03), 0.09, 0.15, gold)
	_ball(body, Vector3(0.0, 3.70, -0.04), Vector3(0.09, 0.04, 0.09), ember, Vector3.ZERO, 10)
	for rv2 in [Vector3(-0.28, 3.42, 0.34), Vector3(0.28, 3.42, 0.34), Vector3(0.0, 3.44, 0.40)]:
		_ball(body, rv2, Vector3.ONE * 0.045, gold, Vector3.ZERO, 6)
	# 巨肩（层叠铁板 + 大铆钉）
	for sx in [-1.0, 1.0]:
		_ball(body, Vector3(sx * 1.03, 2.98, 0.0), Vector3(0.45, 0.36, 0.42), iron_hi, Vector3.ZERO, 18)
		_ball(body, Vector3(sx * 1.14, 2.82, 0.0), Vector3(0.36, 0.26, 0.36), iron, Vector3.ZERO, 16)
		_torus(body, Vector3(sx * 1.04, 2.78, 0.0), 0.34, 0.46, gold, Vector3.ZERO, Vector3(1.0, 1.0, 0.93))
		_cone(body, Vector3(sx * 1.12, 3.22, 0.0), Vector3(sx * 1.32, 3.54, -0.04), 0.12, iron_dk, 8)
		for rv3 in [Vector3(sx * 1.10, 3.02, 0.30), Vector3(sx * 1.18, 2.96, -0.22), Vector3(sx * 1.26, 2.86, 0.10)]:
			_ball(body, rv3, Vector3.ONE * 0.06, gold, Vector3.ZERO, 6)
	# 手臂（粗铁臂 + 活塞 + 铁砧巨拳 / 巨拳）
	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(1.0, 2.92, 0.0)
	body.add_child(arm_l)
	_arm_nodes.append(arm_l)
	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(-1.0, 2.92, 0.0)
	body.add_child(arm_r)
	_arm_nodes.append(arm_r)
	for an in [arm_l, arm_r]:
		var sx3: float = 1.0 if an == arm_l else -1.0
		_limb(an, Vector3.ZERO, Vector3(sx3 * 0.14, -0.62, 0.08), 0.38, 0.33, iron, 14)
		_ball(an, Vector3(sx3 * 0.14, -0.62, 0.08), Vector3(0.34, 0.32, 0.33), iron_hi, Vector3.ZERO, 14)
		_torus(an, Vector3(sx3 * 0.14, -0.62, 0.08), 0.20, 0.34, gold, Vector3(0.0, 0.0, 90.0))
		_limb(an, Vector3(sx3 * 0.14, -0.60, 0.08), Vector3(sx3 * 0.08, -1.24, 0.24), 0.35, 0.30, iron_hi, 14)
		_torus(an, Vector3(sx3 * 0.08, -1.02, 0.18), 0.24, 0.355, iron_dk, Vector3(20.0, 0.0, 0.0), Vector3(1.0, 1.0, 0.95))
		_lock(an, [Vector3(sx3 * 0.18, -0.72, 0.16), Vector3(sx3 * 0.24, -0.92, 0.20), Vector3(sx3 * 0.18, -1.12, 0.26)], [0.045, 0.065, 0.035], forge, 0.25, null, Vector3(sx3 * 0.6, 0.0, 0.8))
		_cyl(an, Vector3(sx3 * 0.30, -0.86, -0.06), 0.055, 0.055, 0.50, iron_dk, Vector3.ZERO, 8)
		_ball(an, Vector3(sx3 * 0.08, -1.30, 0.26), Vector3(0.34, 0.30, 0.36), iron_dk, Vector3.ZERO, 14)
		for rv4 in [Vector3(sx3 * 0.08, -1.22, 0.58), Vector3(sx3 * 0.24, -1.20, 0.48), Vector3(sx3 * -0.08, -1.20, 0.48)]:
			_ball(an, rv4, Vector3.ONE * 0.05, gold, Vector3.ZERO, 6)
	# 左臂巨拳（指节尖刺）
	for i in 3:
		_cone(arm_l, Vector3(0.08 + 0.16 * float(i - 1), -1.48, 0.34), Vector3(0.08 + 0.16 * float(i - 1), -1.72, 0.40), 0.085, iron_hi, 7)
	# 右臂铁砧巨锤拳
	_box(arm_r, Vector3(-0.08, -1.54, 0.34), Vector3(0.70, 0.50, 0.56), iron_dk, Vector3.ZERO)
	_box(arm_r, Vector3(-0.08, -1.54, 0.63), Vector3(0.58, 0.40, 0.05), iron_hi, Vector3.ZERO)
	_box(arm_r, Vector3(-0.08, -1.54, 0.66), Vector3(0.34, 0.07, 0.04), forge, Vector3.ZERO)
	_box(arm_r, Vector3(-0.44, -1.50, 0.34), Vector3(0.09, 0.56, 0.64), gold, Vector3.ZERO)
	_box(arm_r, Vector3(0.28, -1.50, 0.34), Vector3(0.09, 0.56, 0.64), gold, Vector3.ZERO)
	_cone(arm_r, Vector3(-0.08, -1.80, 0.34), Vector3(-0.08, -2.02, 0.34), 0.16, iron_hi, 8)
	# 侧面排气口
	_cyl(body, Vector3(0.76, 2.50, 0.14), 0.10, 0.12, 0.26, iron_dk, Vector3(0.0, 0.0, 58.0), 10)
	_ball(body, Vector3(0.86, 2.44, 0.16), Vector3(0.11, 0.055, 0.11), forge, Vector3(0.0, 0.0, 58.0), 10)


func _queen_arm(sx: float, skin: Color, sleeve: Color, lining: Color, gold: Color) -> Node3D:
	var arm := Node3D.new()
	arm.name = "ArmL" if sx > 0.0 else "ArmR"
	arm.position = Vector3(sx * 0.34, 2.48, 0.02)
	body.add_child(arm)
	_arm_nodes.append(arm)
	_limb(arm, Vector3.ZERO, Vector3(sx * 0.16, -0.28, 0.08), 0.068, 0.055, skin, 10)
	_ball(arm, Vector3(sx * 0.16, -0.28, 0.08), Vector3(0.07, 0.065, 0.07), skin, Vector3.ZERO, 10)
	_limb(arm, Vector3(sx * 0.15, -0.24, 0.08), Vector3(sx * 0.32, -0.56, 0.24), 0.11, 0.22, sleeve, 12, false, false)
	_torus(arm, Vector3(sx * 0.32, -0.56, 0.24), 0.19, 0.245, gold, Vector3(52.0, sx * -34.0, 0.0))
	# 拖垂的长袖
	_lock(arm, [Vector3(sx * 0.15, -0.24, 0.04), Vector3(sx * 0.22, -0.68, 0.0), Vector3(sx * 0.30, -1.10, -0.08)], [0.20, 0.28, 0.10], lining, 0.22, null, Vector3(sx, 0, 0.2))
	_ball(arm, Vector3(sx * 0.34, -0.64, 0.28), Vector3(0.066, 0.060, 0.066), skin, Vector3.ZERO, 10)
	return arm


func _boss_witch_queen() -> void:
	# 女巫谷 · 女巫女王：浮空长裙 + 束腰高领 + 月牙星冠 + 长浅紫发 + 月牙法杖 + 披纱
	_design_h = 3.50
	var black := _p("black")
	var pur := _p("purple")
	var pur_hi := _p("purple_hi")
	var pur_dk := _p("purple_dk")
	var pale := _p("pale")
	var hair := _p("hair")
	var gold := _p("gold")
	var magenta := _p("magenta")
	var cyan := _p("cyan")
	var bonec := _p("bone")
	# 浮空大裙（裙摆离地 0.10，宽 1.02）
	_robe_cone(2.12, 0.10, 0.30, 1.02, pur_dk, black, pur, 9, 24)
	# 前开衩亮紫衬裙 + 金边
	_lock(body, [Vector3(0.0, 2.06, 0.28), Vector3(0.0, 1.52, 0.62), Vector3(0.0, 0.86, 0.86), Vector3(0.0, 0.20, 0.96)], [0.22, 0.34, 0.46, 0.40], pur_hi, 0.16, null, Vector3(0, 0, 1))
	_lock(body, [Vector3(-0.22, 2.04, 0.28), Vector3(-0.40, 1.48, 0.62), Vector3(-0.54, 0.84, 0.84), Vector3(-0.46, 0.22, 0.92)], [0.05, 0.07, 0.08, 0.05], gold, 0.3, null, Vector3(-0.3, 0, 0.9))
	_lock(body, [Vector3(0.22, 2.04, 0.28), Vector3(0.40, 1.48, 0.62), Vector3(0.54, 0.84, 0.84), Vector3(0.46, 0.22, 0.92)], [0.05, 0.07, 0.08, 0.05], gold, 0.3, null, Vector3(0.3, 0, 0.9))
	# 裙面星点与金线
	for sp in [Vector3(-0.54, 1.42, 0.58), Vector3(0.62, 1.06, 0.66), Vector3(-0.70, 0.72, 0.66), Vector3(0.36, 0.52, 0.86), Vector3(-0.24, 0.44, 0.94), Vector3(0.78, 1.46, 0.34)]:
		_ball(body, sp, Vector3(0.045, 0.045, 0.022), Color(0.96, 0.90, 0.62), Vector3(0, 0, 30.0), 6)
	# 裙下鞋尖（黑金尖头鞋）
	for sx in [-1.0, 1.0]:
		_ball(body, Vector3(sx * 0.16, 0.075, 0.76), Vector3(0.10, 0.06, 0.20), black, Vector3.ZERO, 10)
		_cone(body, Vector3(sx * 0.16, 0.07, 0.90), Vector3(sx * 0.16, 0.10, 1.08), 0.055, gold, 7)
	# 背后大披纱（外暗紫、内亮紫，星点）
	_lock(body, [Vector3(0.0, 2.56, -0.22), Vector3(0.10, 1.94, -0.54), Vector3(-0.08, 1.04, -0.80), Vector3(0.08, 0.24, -0.86)], [0.58, 0.98, 1.10, 0.78], pur_dk, 0.15, null, Vector3(0, 0, -1))
	_lock(body, [Vector3(0.0, 2.52, -0.25), Vector3(0.06, 1.90, -0.57), Vector3(-0.04, 1.06, -0.83), Vector3(0.04, 0.30, -0.89)], [0.40, 0.72, 0.80, 0.54], pur, 0.14, null, Vector3(0, 0, -1))
	for sp2 in [Vector3(-0.30, 2.10, -0.42), Vector3(0.34, 1.70, -0.60), Vector3(-0.10, 1.30, -0.74), Vector3(0.40, 0.96, -0.82), Vector3(-0.42, 0.72, -0.84), Vector3(0.14, 0.46, -0.88)]:
		_ball(body, sp2, Vector3(0.05, 0.05, 0.025), Color(0.96, 0.90, 0.62) if int(absf(sp2.x) * 100.0) % 2 == 0 else cyan, Vector3(0, 0, 35.0), 6)
	for i in 4:
		var tx: float = -0.44 + 0.29 * float(i)
		_cone(body, Vector3(tx, 0.32, -0.86), Vector3(tx + 0.05, 0.02, -0.92), 0.11, pur_dk, 6)
	# 高耸立领（头后扇形黑紫羽领 + 金边 + 宝石）
	var collar: Array = [[-0.10, 2.50, -0.20, -0.30, 2.82, -0.30, -0.54, 3.06, -0.34], [-0.18, 2.52, -0.18, -0.64, 2.76, -0.28, -0.98, 2.92, -0.32], [0.10, 2.50, -0.20, 0.30, 2.82, -0.30, 0.54, 3.06, -0.34], [0.18, 2.52, -0.18, 0.64, 2.76, -0.28, 0.98, 2.92, -0.32], [0.0, 2.46, -0.22, 0.0, 2.86, -0.38, 0.0, 3.26, -0.44]]
	for ci in collar.size():
		var cb: Array = collar[ci]
		var ccol: Color = black if ci % 2 == 0 else pur_dk
		_lock(body, [Vector3(float(cb[0]), float(cb[1]), float(cb[2])), Vector3(float(cb[3]), float(cb[4]), float(cb[5])), Vector3(float(cb[6]), float(cb[7]), float(cb[8]))], [0.24, 0.18, 0.028], ccol, 0.42, null, Vector3(0, 0, -1))
		_lock(body, [Vector3(float(cb[3]), float(cb[4]), float(cb[5])), Vector3(float(cb[6]), float(cb[7]), float(cb[8]))], [0.05, 0.018], gold, 0.4, null, Vector3(0, 0, -1))
		_ball(body, Vector3(float(cb[6]), float(cb[7]) - 0.04, float(cb[8]) + 0.04), Vector3(0.045, 0.045, 0.04), pur_hi if ci % 2 == 0 else cyan, Vector3.ZERO, 8)
	# 束腰胸衣（黑 + 金肋 + 交叉系带 + 宝石胸针）
	_cyl(body, Vector3(0.0, 2.24, 0.02), 0.30, 0.33, 0.42, black, Vector3.ZERO, 18)
	_torus(body, Vector3(0.0, 2.04, 0.0), 0.26, 0.36, gold, Vector3.ZERO, Vector3(1.0, 1.0, 0.86))
	for sx in [-1.0, 1.0]:
		_lock(body, [Vector3(sx * 0.08, 2.44, 0.27), Vector3(sx * 0.07, 2.24, 0.33), Vector3(sx * 0.10, 2.04, 0.32)], [0.055, 0.06, 0.05], gold, 0.35, null, Vector3(0, 0, 1))
		_lock(body, [Vector3(sx * 0.26, 2.44, 0.14), Vector3(sx * 0.24, 2.24, 0.20), Vector3(sx * 0.26, 2.04, 0.22)], [0.05, 0.055, 0.045], gold, 0.32, null, Vector3(sx * 0.8, 0, 0.6))
	for lz in 3:
		var ly: float = 2.36 - 0.10 * float(lz)
		_box(body, Vector3(0.0, ly, 0.335), Vector3(0.20, 0.022, 0.02), gold, Vector3(0, 0, 28.0))
		_box(body, Vector3(0.0, ly, 0.338), Vector3(0.20, 0.022, 0.02), gold, Vector3(0, 0, -28.0))
	# 胸衣上缘 + 宝石胸针 + 泡袖肩
	_ball(body, Vector3(0.0, 2.44, 0.05), Vector3(0.34, 0.17, 0.25), pur_dk, Vector3.ZERO, 16)
	_lock(body, [Vector3(-0.26, 2.48, 0.20), Vector3(0.0, 2.40, 0.31), Vector3(0.26, 2.48, 0.20)], [0.06, 0.075, 0.06], gold, 0.4, null, Vector3(0, 0, 1))
	_ball(body, Vector3(0.0, 2.45, 0.30), Vector3(0.085, 0.095, 0.05), magenta, Vector3.ZERO, 10)
	_ball(body, Vector3(0.0, 2.45, 0.34), Vector3(0.035, 0.04, 0.03), Color(1.0, 0.82, 0.94), Vector3.ZERO, 8)
	for sx in [-1.0, 1.0]:
		_ball(body, Vector3(sx * 0.34, 2.52, 0.0), Vector3(0.14, 0.11, 0.13), pur_dk, Vector3.ZERO, 12)
		_torus(body, Vector3(sx * 0.34, 2.52, 0.0), 0.09, 0.15, gold, Vector3.ZERO, Vector3(1.0, 0.75, 1.0))
		for f2 in 3:
			_lock(body, [Vector3(sx * (0.30 + 0.05 * float(f2)), 2.56, 0.02), Vector3(sx * (0.48 + 0.10 * float(f2)), 2.68 + 0.05 * float(f2), -0.02), Vector3(sx * (0.64 + 0.12 * float(f2)), 2.82 + 0.08 * float(f2), -0.06)], [0.10, 0.075, 0.02], black if f2 % 2 == 0 else pur, 0.45, null, Vector3(0, 0, 1))
		_ball(body, Vector3(sx * 0.50, 2.68, 0.04), Vector3(0.04, 0.04, 0.035), cyan, Vector3.ZERO, 8)
	# 颈 + 头（苍白尖下巴 + 洋红魔眼 + 深紫唇）
	_cyl(body, Vector3(0.0, 2.58, 0.03), 0.075, 0.085, 0.18, pale, Vector3.ZERO, 12)
	_ball(body, Vector3(0.0, 2.78, 0.04), Vector3(0.165, 0.195, 0.155), pale, Vector3.ZERO, 16, "Head")
	_ball(body, Vector3(0.0, 2.64, 0.10), Vector3(0.075, 0.075, 0.08), pale, Vector3.ZERO, 12)
	_eyes(body, Vector3(0.0, 2.80, 0.185), 0.13, 0.056, magenta, Color(0.10, 0.025, 0.09), 14.0)
	_lock(body, [Vector3(-0.045, 2.665, 0.175), Vector3(0.0, 2.648, 0.19), Vector3(0.045, 2.665, 0.175)], [0.026, 0.034, 0.026], Color(0.30, 0.055, 0.22), 0.36, null, Vector3(0, 0, 1))
	for sx in [-1.0, 1.0]:
		# 上挑眼线与睫毛
		_lock(body, [Vector3(sx * 0.03, 2.825, 0.195), Vector3(sx * 0.095, 2.835, 0.165), Vector3(sx * 0.145, 2.862, 0.11)], [0.024, 0.030, 0.010], black, 0.35, null, Vector3(0, 0, 1))
		_lock(body, [Vector3(sx * 0.135, 2.855, 0.075), Vector3(sx * 0.185, 2.885, 0.05)], [0.022, 0.006], black, 0.35, null, Vector3(0, 0, 1))
		_lock(body, [Vector3(sx * 0.055, 2.875, 0.175), Vector3(sx * 0.115, 2.895, 0.145), Vector3(sx * 0.16, 2.882, 0.10)], [0.020, 0.022, 0.008], Color(0.34, 0.24, 0.50), 0.35, null, Vector3(0, 0, 1))
		# 耳坠（金 + 紫晶）
		_ball(body, Vector3(sx * 0.16, 2.74, 0.04), Vector3(0.035, 0.055, 0.035), pale, Vector3.ZERO, 8)
		_limb(body, Vector3(sx * 0.165, 2.70, 0.045), Vector3(sx * 0.17, 2.60, 0.05), 0.012, 0.012, gold, 6)
		_ball(body, Vector3(sx * 0.172, 2.57, 0.052), Vector3(0.042, 0.06, 0.042), pur_hi, Vector3.ZERO, 8)
	# 长浅紫发（额发 + 侧发 + 背后大波浪 7 缕）
	_lock(body, [Vector3(-0.12, 2.92, 0.06), Vector3(-0.02, 2.94, 0.15), Vector3(0.10, 2.91, 0.12)], [0.10, 0.11, 0.035], hair, 0.42, null, Vector3(0, 0, 1))
	for sx in [-1.0, 1.0]:
		_lock(body, [Vector3(sx * 0.06, 2.93, 0.10), Vector3(sx * 0.125, 2.86, 0.16), Vector3(sx * 0.155, 2.78, 0.15)], [0.075, 0.085, 0.02], hair, 0.4, null, Vector3(0, 0, 1))
		_lock(body, [Vector3(sx * 0.13, 2.90, 0.02), Vector3(sx * 0.225, 2.70, 0.06), Vector3(sx * 0.245, 2.42, 0.10), Vector3(sx * 0.22, 2.16, 0.10)], [0.13, 0.155, 0.13, 0.035], hair, 0.42, null, Vector3(0, 0, 1))
		_lock(body, [Vector3(sx * 0.14, 2.90, -0.08), Vector3(sx * 0.26, 2.66, -0.18), Vector3(sx * 0.30, 2.32, -0.28), Vector3(sx * 0.26, 1.98, -0.34)], [0.16, 0.19, 0.16, 0.04], hair.darkened(0.10), 0.42, null, Vector3(0, 0, 1))
		_lock(body, [Vector3(sx * 0.08, 2.92, -0.10), Vector3(sx * 0.15, 2.60, -0.24), Vector3(sx * 0.16, 2.16, -0.36), Vector3(sx * 0.20, 1.76, -0.40)], [0.18, 0.21, 0.17, 0.04], hair, 0.42, null, Vector3(0, 0, 1))
	_lock(body, [Vector3(0.0, 2.94, -0.10), Vector3(0.04, 2.62, -0.26), Vector3(-0.04, 2.20, -0.40), Vector3(0.04, 1.84, -0.44)], [0.20, 0.22, 0.18, 0.04], hair.darkened(0.06), 0.42, null, Vector3(0, 0, 1))
	# 星冠头饰（金冠 + 紫宝石 + 高耸月牙）
	_torus(body, Vector3(0.0, 2.93, 0.03), 0.14, 0.185, gold, Vector3(-12.0, 0.0, 0.0), Vector3(1.0, 1.0, 0.9))
	for i in 5:
		var ca: float = lerpf(-1.05, 1.05, float(i) / 4.0)
		var cp: Vector3 = Vector3(sin(ca) * 0.165, 2.95 - 0.03 * absf(ca) * 2.0, cos(ca) * 0.14 + 0.03)
		var ct: Vector3 = cp + Vector3(sin(ca) * 0.05, 0.16 + 0.10 * (1.0 - absf(ca) * 0.6), cos(ca) * 0.03)
		_cone(body, cp, ct, 0.042, gold, 7)
		_ball(body, cp + Vector3(0.0, 0.045, 0.02), Vector3(0.032, 0.032, 0.026), magenta if i % 2 == 0 else cyan, Vector3.ZERO, 8)
	# 大月牙（头后金月环抱紫珠）
	_lock(body, [Vector3(-0.02, 3.02, -0.10), Vector3(-0.24, 3.06, -0.12), Vector3(-0.39, 3.24, -0.14), Vector3(-0.36, 3.46, -0.14), Vector3(-0.20, 3.62, -0.12)], [0.11, 0.12, 0.10, 0.07, 0.014], gold, 0.55, null, Vector3(0, 0, 1))
	_lock(body, [Vector3(0.02, 3.02, -0.10), Vector3(0.24, 3.06, -0.12), Vector3(0.39, 3.24, -0.14), Vector3(0.36, 3.46, -0.14), Vector3(0.20, 3.62, -0.12)], [0.11, 0.12, 0.10, 0.07, 0.014], gold, 0.55, null, Vector3(0, 0, 1))
	_ball(body, Vector3(0.0, 3.22, -0.10), Vector3(0.105, 0.115, 0.07), magenta, Vector3.ZERO, 12)
	_ball(body, Vector3(-0.025, 3.25, -0.045), Vector3(0.032, 0.036, 0.025), Color(1.0, 0.86, 0.96), Vector3.ZERO, 8)
	_torus(body, Vector3(0.0, 3.22, -0.10), 0.10, 0.145, gold, Vector3(90.0, 0.0, 0.0))
	# 手臂：左手托魔焰，右手月牙法杖
	var arm_l := _queen_arm(1.0, pale, pur, pur_dk, gold)
	_ball(arm_l, Vector3(0.36, -0.76, 0.42), Vector3(0.105, 0.13, 0.105), magenta, Vector3.ZERO, 12)
	_ball(arm_l, Vector3(0.34, -0.74, 0.49), Vector3(0.045, 0.05, 0.03), Color(1.0, 0.86, 0.97), Vector3.ZERO, 8)
	_cone(arm_l, Vector3(0.36, -0.70, 0.42), Vector3(0.40, -0.42, 0.46), 0.075, pur_hi, 7)
	for wp in [Vector3(0.24, -0.88, 0.52), Vector3(0.48, -0.84, 0.38), Vector3(0.40, -0.60, 0.30)]:
		_ball(arm_l, wp, Vector3(0.035, 0.035, 0.035), cyan, Vector3.ZERO, 8)
	var arm_r := _queen_arm(-1.0, pale, pur, pur_dk, gold)
	var st := Node3D.new()
	st.name = "Staff"
	st.position = Vector3(-0.34, -0.64, 0.28)
	arm_r.add_child(st)
	_limb(st, Vector3(0.0, -0.78, 0.0), Vector3(0.0, 0.84, 0.0), 0.05, 0.056, black.lightened(0.10), 10)
	for gy in [-0.56, -0.10, 0.36, 0.70]:
		_torus(st, Vector3(0.0, gy, 0.0), 0.055, 0.09, gold, Vector3(0.0, 0.0, 10.0))
	# 杖头大月牙 + 紫晶球 + 悬浮碎晶
	_lock(st, [Vector3(0.0, 0.72, 0.0), Vector3(-0.20, 0.78, 0.0), Vector3(-0.33, 0.94, 0.0), Vector3(-0.28, 1.14, 0.0), Vector3(-0.10, 1.24, 0.0)], [0.09, 0.115, 0.105, 0.075, 0.016], gold, 0.55, null, Vector3(0, 0, 1))
	_lock(st, [Vector3(0.0, 0.72, 0.0), Vector3(0.20, 0.78, 0.0), Vector3(0.33, 0.94, 0.0), Vector3(0.28, 1.14, 0.0), Vector3(0.10, 1.24, 0.0)], [0.09, 0.115, 0.105, 0.075, 0.016], gold, 0.55, null, Vector3(0, 0, 1))
	_ball(st, Vector3(0.0, 0.98, 0.04), Vector3(0.135, 0.155, 0.12), magenta, Vector3.ZERO, 14)
	_ball(st, Vector3(-0.035, 1.02, 0.125), Vector3(0.042, 0.048, 0.03), Color(1.0, 0.86, 0.96), Vector3.ZERO, 8)
	_torus(st, Vector3(0.0, 0.98, 0.04), 0.12, 0.17, gold, Vector3(90.0, 0.0, 0.0))
	for sp3 in [Vector3(0.22, 1.08, 0.08), Vector3(-0.24, 1.20, 0.06), Vector3(0.10, 1.30, 0.02), Vector3(0.20, 0.78, 0.10)]:
		_ball(st, sp3, Vector3(0.035, 0.05, 0.035), cyan if sp3.y > 1.1 else pur_hi, Vector3.ZERO, 8)
	# 环绕周身的幽光鬼火
	for gp in [Vector3(0.92, 1.42, 0.30), Vector3(-0.98, 1.82, 0.10), Vector3(0.80, 2.62, -0.16), Vector3(-0.72, 0.50, 0.56), Vector3(0.52, 0.34, -0.62), Vector3(-0.90, 0.94, -0.40)]:
		_ball(body, gp, Vector3(0.075, 0.10, 0.075), cyan if gp.y > 1.5 else pur_hi, Vector3.ZERO, 10)
		_cone(body, gp + Vector3(0.0, 0.03, 0.0), gp + Vector3(0.04, 0.24, 0.0), 0.065, cyan if gp.y > 1.5 else magenta, 7)
		_ball(body, gp + Vector3(0.0, 0.02, 0.03), Vector3(0.045, 0.065, 0.045), Color(0.95, 1.0, 0.98), Vector3.ZERO, 8)


func _boss_demon() -> void:
	# 魔王城 · 魔王 · 烬灭之主：黑曜重甲 + 胸口熔核 + 多层巨角王冠 + 骨翼 + 巨剑 + 余烬披风 + 尾
	_design_h = 4.40
	var plate := _p("plate")
	var plate_hi := _p("plate_hi")
	var dark := _p("dark")
	var horn := _p("horn")
	var ash := _p("ash")
	var ember := _p("ember")
	var glowc := _p("glow")
	var crim := _p("crimson")
	var wine := _p("wine")
	var bonec := _p("bone")
	var gold := _p("gold")
	# 巨腿 + 蹄足 + 膝刺
	for sx in [-1.0, 1.0]:
		_limb(body, Vector3(sx * 0.42, 1.82, 0.0), Vector3(sx * 0.47, 1.02, 0.03), 0.38, 0.32, plate, 14)
		_ball(body, Vector3(sx * 0.47, 1.00, 0.15), Vector3(0.33, 0.29, 0.31), plate_hi, Vector3.ZERO, 14)
		_cone(body, Vector3(sx * 0.47, 1.02, 0.36), Vector3(sx * 0.47, 1.24, 0.64), 0.115, horn, 8)
		_limb(body, Vector3(sx * 0.47, 0.96, 0.03), Vector3(sx * 0.49, 0.32, 0.05), 0.34, 0.28, plate_hi, 14)
		_torus(body, Vector3(sx * 0.49, 0.56, 0.05), 0.22, 0.33, ember, Vector3.ZERO, Vector3(1.0, 1.0, 0.94))
		_torus(body, Vector3(sx * 0.48, 0.88, 0.06), 0.24, 0.36, horn, Vector3.ZERO, Vector3(1.0, 1.0, 0.94))
		_lock(body, [Vector3(sx * 0.20, 1.40, 0.30), Vector3(sx * 0.28, 1.22, 0.36), Vector3(sx * 0.24, 1.02, 0.34)], [0.05, 0.065, 0.03], ember, 0.26, null, Vector3(sx * 0.3, 0, 0.9))
		_ball(body, Vector3(sx * 0.49, 0.16, 0.16), Vector3(0.34, 0.20, 0.46), horn, Vector3.ZERO, 16)
		for c in 2:
			_cone(body, Vector3(sx * (0.32 + 0.32 * float(c)), 0.15, 0.46), Vector3(sx * (0.30 + 0.34 * float(c)), 0.06, 0.78), 0.115, ash, 7)
		_torus(body, Vector3(sx * 0.49, 0.24, 0.10), 0.20, 0.29, plate_hi, Vector3(-16.0, 0.0, 0.0), Vector3(1.0, 1.0, 0.94))
	# 骨盆 + 骨质腰扣 + 垂甲 + 侧链
	_ball(body, Vector3(0.0, 1.90, 0.0), Vector3(0.66, 0.44, 0.54), plate, Vector3.ZERO, 18)
	_torus(body, Vector3(0.0, 2.06, 0.0), 0.48, 0.66, horn, Vector3.ZERO, Vector3(1.0, 1.0, 0.84))
	_torus(body, Vector3(0.0, 2.06, 0.0), 0.66, 0.71, ember, Vector3.ZERO, Vector3(1.0, 1.0, 0.84))
	# 骷髅腰扣
	_ball(body, Vector3(0.0, 2.04, 0.52), Vector3(0.15, 0.14, 0.10), bonec, Vector3.ZERO, 12)
	_box(body, Vector3(0.0, 1.96, 0.56), Vector3(0.14, 0.08, 0.08), bonec, Vector3.ZERO)
	_ball(body, Vector3(-0.06, 2.05, 0.61), Vector3(0.036, 0.042, 0.03), Color(0.06, 0.02, 0.02), Vector3.ZERO, 8)
	_ball(body, Vector3(0.06, 2.05, 0.61), Vector3(0.036, 0.042, 0.03), ember, Vector3.ZERO, 8)
	for sx in [-1.0, 1.0]:
		_lock(body, [Vector3(sx * 0.14, 2.10, 0.56), Vector3(sx * 0.30, 2.22, 0.50), Vector3(sx * 0.42, 2.34, 0.44)], [0.085, 0.065, 0.016], horn, 0.65, null, Vector3(0, 0, 1))
	# 垂甲片（前 3 + 侧 2）
	for i in 3:
		var ta: float = -0.46 + 0.46 * float(i)
		_lock(body, [Vector3(sin(ta) * 0.46, 2.02, cos(ta) * 0.44 + 0.10), Vector3(sin(ta) * 0.54, 1.68, cos(ta) * 0.52 + 0.12), Vector3(sin(ta) * 0.46, 1.34, cos(ta) * 0.46 + 0.12)], [0.22, 0.28, 0.06], plate_hi if i == 1 else plate, 0.24, null, Vector3(sin(ta), 0.0, cos(ta)))
		_cone(body, Vector3(sin(ta) * 0.47, 1.44, cos(ta) * 0.47 + 0.12), Vector3(sin(ta) * 0.44, 1.20, cos(ta) * 0.44 + 0.12), 0.065, ember, 7)
		_torus(body, Vector3(sin(ta) * 0.50, 1.82, cos(ta) * 0.48 + 0.11), 0.09, 0.15, gold, Vector3(78.0, ta * 180.0 / PI, 0.0))
	for sx in [-1.0, 1.0]:
		for lk in 3:
			_torus(body, Vector3(sx * (0.66 + 0.02 * float(lk)), 1.86 - 0.18 * float(lk), 0.10), 0.075, 0.125, ash, Vector3(0.0, 0.0, 90.0 + sx * 12.0), Vector3(1.0, 1.3, 1.0))
	# 胸甲（多层重板）+ 熔核炉膛
	_ball(body, Vector3(0.0, 2.64, 0.0), Vector3(0.88, 0.80, 0.66), plate, Vector3.ZERO, 20)
	_ball(body, Vector3(0.0, 2.98, 0.22), Vector3(0.72, 0.46, 0.52), plate_hi, Vector3.ZERO, 18)
	_ball(body, Vector3(0.0, 2.18, 0.14), Vector3(0.72, 0.38, 0.58), plate, Vector3.ZERO, 18)
	for sx in [-1.0, 1.0]:
		_lock(body, [Vector3(sx * 0.30, 3.20, 0.34), Vector3(sx * 0.62, 3.04, 0.36), Vector3(sx * 0.82, 2.76, 0.24), Vector3(sx * 0.78, 2.42, 0.22)], [0.20, 0.24, 0.22, 0.16], plate_hi, 0.28, null, Vector3(sx * 0.4, 0.4, 0.8))
		_lock(body, [Vector3(sx * 0.40, 2.30, 0.46), Vector3(sx * 0.62, 2.16, 0.38), Vector3(sx * 0.74, 1.96, 0.26)], [0.15, 0.18, 0.12], plate, 0.28, null, Vector3(sx * 0.4, 0.2, 0.9))
		_ball(body, Vector3(sx * 0.58, 3.08, 0.42), Vector3.ONE * 0.06, ember, Vector3.ZERO, 6)
		_ball(body, Vector3(sx * 0.70, 2.66, 0.34), Vector3.ONE * 0.055, gold, Vector3.ZERO, 6)
	# 胸口熔核（暗膛 + 橙核 + 亮芯 + 5 竖栅 + 2 横栅 + 铁框）
	_ball(body, Vector3(0.0, 2.66, 0.58), Vector3(0.37, 0.41, 0.17), dark, Vector3.ZERO, 18)
	_ball(body, Vector3(0.0, 2.64, 0.66), Vector3(0.27, 0.31, 0.13), ember, Vector3.ZERO, 16)
	_ball(body, Vector3(0.0, 2.62, 0.72), Vector3(0.14, 0.17, 0.08), glowc, Vector3.ZERO, 12)
	_ball(body, Vector3(0.0, 2.59, 0.76), Vector3(0.065, 0.075, 0.05), Color(1.0, 0.95, 0.72), Vector3.ZERO, 10)
	for i in 5:
		var gx: float = -0.24 + 0.12 * float(i)
		_box(body, Vector3(gx, 2.66, 0.80), Vector3(0.055, 0.62, 0.065), plate, Vector3.ZERO)
	for gy2 in [2.86, 2.46]:
		_box(body, Vector3(0.0, gy2, 0.81), Vector3(0.68, 0.06, 0.075), plate, Vector3.ZERO)
	_lock(body, [Vector3(-0.46, 2.62, 0.58), Vector3(-0.42, 2.88, 0.60), Vector3(0.0, 3.04, 0.64), Vector3(0.42, 2.88, 0.60), Vector3(0.46, 2.62, 0.58)], [0.12, 0.14, 0.15, 0.14, 0.12], plate_hi, 0.36, null, Vector3(0, 0, 1))
	_lock(body, [Vector3(-0.46, 2.44, 0.58), Vector3(-0.42, 2.34, 0.62), Vector3(0.0, 2.28, 0.66), Vector3(0.42, 2.34, 0.62), Vector3(0.46, 2.44, 0.58)], [0.12, 0.14, 0.15, 0.14, 0.12], plate_hi, 0.36, null, Vector3(0, 0, 1))
	# 胸甲余烬裂纹
	for sx in [-1.0, 1.0]:
		_lock(body, [Vector3(sx * 0.52, 3.02, 0.42), Vector3(sx * 0.70, 2.84, 0.38), Vector3(sx * 0.78, 2.60, 0.32)], [0.05, 0.07, 0.035], ember, 0.25, null, Vector3(sx * 0.6, 0.2, 0.8))
		_lock(body, [Vector3(sx * 0.30, 2.06, 0.52), Vector3(sx * 0.42, 1.90, 0.46), Vector3(sx * 0.36, 1.72, 0.40)], [0.045, 0.06, 0.03], ember, 0.25, null, Vector3(sx * 0.4, 0.0, 0.9))
	# 背脊巨刺 + 高领甲
	for i in 5:
		_cone(body, Vector3(0.0, 3.32 - 0.26 * float(i), -0.40 - 0.06 * float(i)), Vector3(0.0, 3.50 - 0.26 * float(i), -0.74 - 0.06 * float(i)), 0.14, horn, 8)
	for sx in [-1.0, 1.0]:
		_lock(body, [Vector3(sx * 0.24, 3.26, -0.12), Vector3(sx * 0.36, 3.52, -0.26), Vector3(sx * 0.42, 3.80, -0.42)], [0.24, 0.18, 0.028], plate, 0.5, null, Vector3(0, 0, 1))
		_torus(body, Vector3(sx * 0.31, 3.44, -0.20), 0.08, 0.135, ember, Vector3(0.0, 0.0, sx * -24.0), Vector3(1.0, 1.0, 1.0))
	# 巨大肩甲（双层 + 巨型弯角 + 尖刺 + 熔边）
	for sx in [-1.0, 1.0]:
		_ball(body, Vector3(sx * 1.02, 3.06, 0.0), Vector3(0.50, 0.38, 0.46), plate_hi, Vector3.ZERO, 18)
		_ball(body, Vector3(sx * 1.16, 2.88, 0.0), Vector3(0.38, 0.28, 0.38), plate, Vector3.ZERO, 16)
		_ball(body, Vector3(sx * 0.92, 3.24, 0.0), Vector3(0.30, 0.22, 0.32), plate_hi, Vector3.ZERO, 14)
		_torus(body, Vector3(sx * 1.06, 2.80, 0.0), 0.34, 0.49, ember, Vector3.ZERO, Vector3(1.0, 1.0, 0.92))
		# 巨型肩角
		_lock(body, [Vector3(sx * 0.96, 3.30, 0.0), Vector3(sx * 1.28, 3.44, -0.02), Vector3(sx * 1.56, 3.66, -0.05), Vector3(sx * 1.68, 3.98, -0.02), Vector3(sx * 1.52, 4.22, 0.03)], [0.20, 0.19, 0.15, 0.10, 0.02], horn, 0.76, null, Vector3(0, 0, 1))
		_torus(body, Vector3(sx * 1.38, 3.52, -0.03), 0.11, 0.185, ember, Vector3(0.0, 0.0, sx * 58.0))
		_cone(body, Vector3(sx * 1.22, 3.20, 0.14), Vector3(sx * 1.56, 3.44, 0.20), 0.115, horn, 8)
		_cone(body, Vector3(sx * 1.28, 2.94, -0.20), Vector3(sx * 1.56, 3.10, -0.42), 0.10, horn, 8)
		for rv in [Vector3(sx * 1.04, 3.24, 0.36), Vector3(sx * 1.22, 3.06, 0.32), Vector3(sx * 1.28, 2.90, -0.20)]:
			_ball(body, rv, Vector3.ONE * 0.06, ember if int(rv.z * 100.0) % 2 == 0 else gold, Vector3.ZERO, 6)
	# 骨翼（两片大蝠翼，可随动画扑动）
	for sx in [-1.0, 1.0]:
		var w := Node3D.new()
		w.name = "WingL" if sx > 0.0 else "WingR"
		w.position = Vector3(sx * 0.40, 2.98, -0.40)
		body.add_child(w)
		_wing_nodes.append(w)
		var hub: Vector3 = Vector3.ZERO
		var rim: Array = [Vector3(sx * 0.42, 0.58, -0.10), Vector3(sx * 1.08, 0.92, -0.26), Vector3(sx * 1.84, 0.80, -0.38), Vector3(sx * 1.66, 0.32, -0.36), Vector3(sx * 1.48, -0.12, -0.30), Vector3(sx * 1.18, 0.08, -0.26), Vector3(sx * 0.98, -0.42, -0.20), Vector3(sx * 0.66, -0.10, -0.15), Vector3(sx * 0.26, 0.10, -0.08)]
		_fan(w, hub, rim, wine, "WingMembrane")
		var arm_seq: Array = [hub, rim[0], rim[1], rim[2]]
		for ai in arm_seq.size() - 1:
			_limb(w, arm_seq[ai], arm_seq[ai + 1], 0.128, 0.085, horn, 9)
		for fi in [3, 4, 5, 6, 7, 8]:
			_limb(w, rim[1], rim[fi], 0.055, 0.022, horn, 7, false, false)
		_cone(w, rim[1], rim[1] + Vector3(sx * 0.10, 0.30, 0.0), 0.075, bonec, 7)
		_cone(w, rim[2], rim[2] + Vector3(sx * 0.24, 0.16, 0.02), 0.06, horn, 7)
		_ball(w, Vector3(sx * 1.18, 0.30, -0.24), Vector3(0.22, 0.16, 0.025), ember, Vector3.ZERO, 10)
		_ball(w, Vector3(sx * 0.82, 0.06, -0.20), Vector3(0.12, 0.10, 0.022), ember, Vector3.ZERO, 8)
	# 巨尾（从后腰拖到身后，带骨刺与余烬尾焰）
	_lock(body, [Vector3(0.0, 1.94, -0.46), Vector3(0.10, 1.34, -1.02), Vector3(0.24, 0.72, -1.36), Vector3(0.16, 0.28, -1.55)], [0.56, 0.44, 0.32, 0.12], plate, 0.82, null, Vector3(0, 0.3, -1))
	for tp in [[0.06, 1.50, -0.90], [0.16, 0.98, -1.22], [0.24, 0.52, -1.44]]:
		_cone(body, Vector3(float(tp[0]), float(tp[1]), float(tp[2])), Vector3(float(tp[0]) - 0.02, float(tp[1]) + 0.26, float(tp[2]) - 0.28), 0.09, horn, 7)
	_ball(body, Vector3(0.16, 0.24, -1.56), Vector3(0.15, 0.15, 0.15), ember, Vector3.ZERO, 12)
	_cone(body, Vector3(0.16, 0.26, -1.56), Vector3(0.16, 0.54, -1.66), 0.14, ember, 8)
	_cone(body, Vector3(0.16, 0.28, -1.56), Vector3(0.18, 0.44, -1.62), 0.08, glowc, 7)
	# 头：黑甲头盔 + 骷髅面 + 燃烧眼 + 双层巨角 + 冠刺 + 余烬背光环
	_ball(body, Vector3(0.0, 3.48, 0.06), Vector3(0.25, 0.28, 0.24), horn, Vector3.ZERO, 18, "Head")
	_ball(body, Vector3(0.0, 3.48, 0.18), Vector3(0.20, 0.20, 0.12), plate_hi, Vector3.ZERO, 14)
	_ball(body, Vector3(0.0, 3.42, 0.27), Vector3(0.12, 0.085, 0.07), horn, Vector3.ZERO, 10)
	_lock(body, [Vector3(-0.13, 3.36, 0.22), Vector3(0.0, 3.32, 0.28), Vector3(0.13, 3.36, 0.22)], [0.06, 0.08, 0.06], bonec, 0.4, null, Vector3(0, 0, 1))
	for sx in [-1.0, 1.0]:
		_cone(body, Vector3(sx * 0.085, 3.35, 0.265), Vector3(sx * 0.085, 3.405, 0.275), 0.032, bonec, 6)
		_cone(body, Vector3(sx * 0.045, 3.325, 0.275), Vector3(sx * 0.045, 3.28, 0.28), 0.03, bonec, 6)
	_eyes(body, Vector3(0.0, 3.50, 0.285), 0.175, 0.060, glowc, Color(0.16, 0.02, 0.02), 18.0)
	# 主巨角
	for sx in [-1.0, 1.0]:
		_lock(body, [Vector3(sx * 0.16, 3.60, 0.0), Vector3(sx * 0.42, 3.72, -0.02), Vector3(sx * 0.66, 3.96, -0.05), Vector3(sx * 0.68, 4.24, -0.02), Vector3(sx * 0.48, 4.40, 0.02)], [0.21, 0.20, 0.16, 0.10, 0.02], horn, 0.78, null, Vector3(0, 0, 1))
		_torus(body, Vector3(sx * 0.50, 3.80, -0.03), 0.12, 0.20, ember, Vector3(0.0, 0.0, sx * 54.0))
		_torus(body, Vector3(sx * 0.62, 4.06, -0.04), 0.08, 0.15, ember, Vector3(0.0, 0.0, sx * 76.0))
		# 第二对（下弯角）
		_lock(body, [Vector3(sx * 0.18, 3.42, 0.08), Vector3(sx * 0.40, 3.38, 0.16), Vector3(sx * 0.58, 3.24, 0.22), Vector3(sx * 0.58, 3.06, 0.20)], [0.15, 0.13, 0.085, 0.018], horn, 0.76, null, Vector3(0, 0, 1))
		_torus(body, Vector3(sx * 0.45, 3.34, 0.18), 0.06, 0.11, ember, Vector3(0.0, 0.0, sx * 125.0))
	# 头顶王冠刺 + 中央余烬宝石
	for i in 5:
		var cx: float = -0.16 + 0.08 * float(i)
		var ch: float = 0.24 + (0.14 if i == 2 else (0.06 if i % 2 == 0 else 0.0))
		_cone(body, Vector3(cx, 3.72, 0.04), Vector3(cx * 1.5, 3.80 + ch, 0.0), 0.065, ember if i == 2 else horn, 7)
	_ball(body, Vector3(0.0, 4.06, 0.03), Vector3(0.07, 0.10, 0.07), glowc, Vector3.ZERO, 10)
	# 头部余烬光环（背后火环）
	_torus(body, Vector3(0.0, 3.66, -0.40), 0.47, 0.56, ember, Vector3(76.0, 0.0, 0.0), Vector3(1.0, 1.0, 1.0))
	_torus(body, Vector3(0.0, 3.66, -0.44), 0.58, 0.62, gold, Vector3(76.0, 0.0, 0.0), Vector3(1.0, 1.0, 1.0))
	for i in 6:
		var ha: float = PI * float(i) / 5.0 - PI * 0.5
		_cone(body, Vector3(cos(ha) * 0.56, 3.66 + sin(ha) * 0.56 * 0.97, -0.42), Vector3(cos(ha) * 0.72, 3.66 + sin(ha) * 0.76 * 0.97, -0.46), 0.055, ember if i % 2 == 0 else gold, 6)
	# 余烬破披风（在骨翼下方向后拖地）
	_lock(body, [Vector3(0.0, 3.06, -0.50), Vector3(0.10, 2.30, -0.66), Vector3(-0.08, 1.30, -0.74), Vector3(0.08, 0.30, -0.80)], [0.75, 1.08, 1.08, 0.72], crim.darkened(0.22), 0.14, null, Vector3(0, 0, -1))
	_lock(body, [Vector3(0.0, 3.02, -0.52), Vector3(0.06, 2.26, -0.68), Vector3(-0.04, 1.32, -0.76), Vector3(0.05, 0.36, -0.82)], [0.56, 0.84, 0.84, 0.52], wine, 0.13, null, Vector3(0, 0, -1))
	for i in 5:
		var fx: float = -0.48 + 0.24 * float(i)
		_cone(body, Vector3(fx, 0.42, -0.80), Vector3(fx + 0.05, 0.06, -0.86), 0.13, wine if i % 2 == 0 else crim.darkened(0.2), 6)
	# 手臂（重甲 + 骨爪 + 熔纹 + 骨刺肘）
	var arm_l := Node3D.new()
	arm_l.name = "ArmL"
	arm_l.position = Vector3(1.0, 3.02, 0.0)
	body.add_child(arm_l)
	_arm_nodes.append(arm_l)
	var arm_r := Node3D.new()
	arm_r.name = "ArmR"
	arm_r.position = Vector3(-1.0, 3.02, 0.0)
	body.add_child(arm_r)
	_arm_nodes.append(arm_r)
	for an in [arm_l, arm_r]:
		var sx3: float = 1.0 if an == arm_l else -1.0
		_limb(an, Vector3.ZERO, Vector3(sx3 * 0.16, -0.62, 0.08), 0.37, 0.31, plate, 14)
		_ball(an, Vector3(sx3 * 0.16, -0.62, 0.08), Vector3(0.33, 0.30, 0.32), plate_hi, Vector3.ZERO, 14)
		_torus(an, Vector3(sx3 * 0.16, -0.62, 0.08), 0.22, 0.34, ember, Vector3(0.0, 0.0, 90.0))
		_cone(an, Vector3(sx3 * 0.18, -0.58, -0.10), Vector3(sx3 * 0.40, -0.44, -0.44), 0.11, horn, 8)
		_limb(an, Vector3(sx3 * 0.16, -0.60, 0.08), Vector3(sx3 * 0.10, -1.22, 0.24), 0.34, 0.29, plate_hi, 14)
		_torus(an, Vector3(sx3 * 0.10, -0.94, 0.16), 0.24, 0.355, horn, Vector3(18.0, 0.0, 0.0), Vector3(1.0, 1.0, 0.95))
		_lock(an, [Vector3(sx3 * 0.26, -0.70, 0.16), Vector3(sx3 * 0.32, -0.90, 0.22), Vector3(sx3 * 0.26, -1.10, 0.28)], [0.045, 0.065, 0.035], ember, 0.25, null, Vector3(sx3 * 0.6, 0.0, 0.8))
		_ball(an, Vector3(sx3 * 0.10, -1.28, 0.26), Vector3(0.31, 0.27, 0.32), plate, Vector3.ZERO, 14)
		var hc: Vector3 = Vector3(sx3 * 0.10, -1.32, 0.28)
		for c2 in 3:
			var ca2: float = -0.55 + 0.55 * float(c2)
			_lock(an, [hc + Vector3(sx3 * ca2 * 0.16, -0.04, 0.10), hc + Vector3(sx3 * ca2 * 0.20, -0.22, 0.26), hc + Vector3(sx3 * ca2 * 0.18, -0.38, 0.42)], [0.11, 0.08, 0.016], bonec, 0.68, null, Vector3(0, 0, 1))
	# 左手托黑焰
	_ball(arm_l, Vector3(0.10, -1.44, 0.52), Vector3(0.14, 0.18, 0.14), crim, Vector3.ZERO, 12)
	_ball(arm_l, Vector3(0.10, -1.42, 0.56), Vector3(0.095, 0.13, 0.10), ember, Vector3.ZERO, 12)
	_cone(arm_l, Vector3(0.10, -1.36, 0.56), Vector3(0.14, -0.98, 0.60), 0.10, ember, 8)
	_cone(arm_l, Vector3(0.10, -1.32, 0.56), Vector3(0.12, -1.10, 0.58), 0.055, glowc, 7)
	# 右手 · 烬灭巨剑（黑刃 + 余烬中脊 + 双侧倒刺 + 骷髅护手）
	var sw := Node3D.new()
	sw.name = "Sword"
	sw.position = Vector3(-1.46, 1.78, 0.36)
	sw.rotation_degrees = Vector3(0.0, 0.0, -17.0)
	sw.scale = Vector3(1.14, 1.14, 1.14)
	body.add_child(sw)
	_limb(sw, Vector3(0.0, -0.42, 0.0), Vector3(0.0, 0.20, 0.0), 0.07, 0.08, dark, 12)
	for gy3 in [-0.30, -0.10, 0.08]:
		_torus(sw, Vector3(0.0, gy3, 0.0), 0.065, 0.10, ember if gy3 > 0.0 else gold)
	_ball(sw, Vector3(0.0, -0.48, 0.0), Vector3(0.13, 0.15, 0.13), bonec, Vector3.ZERO, 12)
	_ball(sw, Vector3(-0.045, -0.49, 0.10), Vector3(0.03, 0.036, 0.025), Color(0.05, 0.02, 0.02), Vector3.ZERO, 6)
	_ball(sw, Vector3(0.045, -0.49, 0.10), Vector3(0.03, 0.036, 0.025), Color(0.05, 0.02, 0.02), Vector3.ZERO, 6)
	for sx in [-1.0, 1.0]:
		_cone(sw, Vector3(sx * 0.06, -0.52, 0.0), Vector3(sx * 0.20, -0.62, 0.0), 0.055, horn, 6)
	# 护手（长骨角十字）
	_box(sw, Vector3(0.0, 0.24, 0.0), Vector3(0.86, 0.13, 0.20), horn, Vector3.ZERO)
	_lock(sw, [Vector3(-0.42, 0.24, 0.0), Vector3(-0.64, 0.34, 0.0), Vector3(-0.80, 0.56, 0.0)], [0.13, 0.095, 0.02], horn, 0.66, null, Vector3(0, 0, 1))
	_lock(sw, [Vector3(0.42, 0.24, 0.0), Vector3(0.64, 0.34, 0.0), Vector3(0.80, 0.56, 0.0)], [0.13, 0.095, 0.02], horn, 0.66, null, Vector3(0, 0, 1))
	_box(sw, Vector3(0.0, 0.24, 0.11), Vector3(0.22, 0.12, 0.05), ember, Vector3.ZERO)
	# 宽刃
	_lock(sw, [Vector3(0.0, 0.30, 0.0), Vector3(0.02, 0.76, 0.0), Vector3(-0.02, 1.26, 0.0), Vector3(0.0, 1.58, 0.0), Vector3(0.0, 1.74, 0.0)], [0.26, 0.36, 0.33, 0.18, 0.018], Color(0.58, 0.36, 0.35), 0.32, null, Vector3(0, 0, 1))
	_lock(sw, [Vector3(0.0, 0.30, 0.13), Vector3(0.01, 0.76, 0.13), Vector3(-0.01, 1.26, 0.13), Vector3(0.0, 1.64, 0.13)], [0.09, 0.115, 0.095, 0.016], ember, 0.26, null, Vector3(0, 0, 1))
	_lock(sw, [Vector3(0.0, 0.48, 0.178), Vector3(0.01, 0.80, 0.178), Vector3(-0.01, 1.20, 0.178)], [0.034, 0.052, 0.03], glowc, 0.22, null, Vector3(0, 0, 1))
	# 刃上倒刺（贴刃缘）
	for ny in [0.54, 0.86, 1.18, 1.42]:
		_cone(sw, Vector3(0.16, ny, 0.0), Vector3(0.34, ny + 0.12, 0.0), 0.085, horn, 7)
		_cone(sw, Vector3(-0.16, ny, 0.0), Vector3(-0.34, ny + 0.12, 0.0), 0.085, horn, 7)
	# 刃身余烬宝石 + 护手上的锁链
	_ball(sw, Vector3(0.0, 0.44, 0.10), Vector3(0.11, 0.12, 0.08), ember, Vector3.ZERO, 12)
	_ball(sw, Vector3(0.0, 1.32, 0.10), Vector3(0.08, 0.10, 0.06), glowc, Vector3.ZERO, 10)
	for lk2 in 4:
		_torus(sw, Vector3(0.46 + 0.09 * float(lk2), 0.18 - 0.12 * float(lk2), 0.04), 0.055, 0.10, ash, Vector3(0.0, 0.0, 30.0 + 22.0 * float(lk2)), Vector3(1.25, 1.0, 1.0))


func _build_boss() -> void:
	match _theme:
		1: _boss_treant()
		2: _boss_golem()
		3: _boss_witch_queen()
		_: _boss_demon()


# ================================================================ 动画（idle / move / attack / hurt / death）

func _track(anim: Animation, path: String, keys: Array) -> void:
	var ti: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(ti, path)
	anim.track_set_interpolation_type(ti, Animation.INTERPOLATION_CUBIC)
	for k in keys:
		anim.track_insert_key(ti, float(k[0]), k[1])


func _build_animations() -> void:
	ap = AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	add_child(ap)
	ap.root_node = NodePath("..")
	var lib := AnimationLibrary.new()
	var slime: bool = _kind == 0
	var dur_i: float = 1.3 if slime else 1.7
	# ---------- idle
	var a := Animation.new()
	a.length = dur_i
	a.loop_mode = Animation.LOOP_LINEAR
	if slime:
		_track(a, "Body:position", [[0.0, Vector3.ZERO], [dur_i * 0.5, Vector3(0.0, 0.025, 0.0)], [dur_i, Vector3.ZERO]])
		_track(a, "Body:scale", [[0.0, Vector3.ONE], [dur_i * 0.5, Vector3(1.05, 0.93, 1.05)], [dur_i, Vector3.ONE]])
	else:
		_track(a, "Body:position", [[0.0, Vector3.ZERO], [dur_i * 0.25, Vector3(0.0, 0.055, 0.0)], [dur_i * 0.5, Vector3(0.0, 0.0, 0.0)], [dur_i * 0.75, Vector3(0.0, 0.035, 0.0)], [dur_i, Vector3.ZERO]])
		_track(a, "Body:rotation", [[0.0, Vector3.ZERO], [dur_i * 0.5, Vector3(0.035, 0.0, 0.0)], [dur_i, Vector3.ZERO]])
	for w in _wing_nodes:
		var sgn: float = 1.0 if (w as Node3D).position.x > 0.0 else -1.0
		_track(a, "%s:rotation" % String((w as Node3D).name), [[0.0, Vector3.ZERO], [dur_i * 0.25, Vector3(0.0, 0.0, sgn * 0.34)], [dur_i * 0.5, Vector3(0.0, 0.0, sgn * -0.10)], [dur_i * 0.75, Vector3(0.0, 0.0, sgn * 0.26)], [dur_i, Vector3.ZERO]])
	for an in _arm_nodes:
		var sgn2: float = 1.0 if (an as Node3D).position.x > 0.0 else -1.0
		_track(a, "%s:rotation" % String((an as Node3D).name), [[0.0, Vector3.ZERO], [dur_i * 0.5, Vector3(0.05, 0.0, sgn2 * 0.04)], [dur_i, Vector3.ZERO]])
	lib.add_animation("idle", a)
	# ---------- move
	a = Animation.new()
	a.length = 0.6
	a.loop_mode = Animation.LOOP_LINEAR
	if slime:
		_track(a, "Body:position", [[0.0, Vector3.ZERO], [0.15, Vector3(0.0, 0.10, 0.0)], [0.30, Vector3(0.0, 0.0, 0.0)], [0.45, Vector3(0.0, 0.06, 0.0)], [0.60, Vector3.ZERO]])
		_track(a, "Body:scale", [[0.0, Vector3.ONE], [0.15, Vector3(0.92, 1.10, 0.92)], [0.30, Vector3(1.10, 0.88, 1.10)], [0.45, Vector3(0.96, 1.05, 0.96)], [0.60, Vector3.ONE]])
		_track(a, "Body:rotation", [[0.0, Vector3.ZERO], [0.15, Vector3(0.06, 0.0, 0.10)], [0.45, Vector3(0.06, 0.0, -0.10)], [0.60, Vector3(0.06, 0.0, 0.0)]])
	else:
		_track(a, "Body:position", [[0.0, Vector3.ZERO], [0.15, Vector3(0.0, 0.08, 0.0)], [0.30, Vector3(0.0, 0.0, 0.0)], [0.45, Vector3(0.0, 0.06, 0.0)], [0.60, Vector3.ZERO]])
		_track(a, "Body:rotation", [[0.0, Vector3(0.10, 0.0, 0.04)], [0.30, Vector3(0.10, 0.0, -0.04)], [0.60, Vector3(0.10, 0.0, 0.04)]])
	for w in _wing_nodes:
		var sgn3: float = 1.0 if (w as Node3D).position.x > 0.0 else -1.0
		_track(a, "%s:rotation" % String((w as Node3D).name), [[0.0, Vector3(0.0, 0.0, sgn3 * -0.15)], [0.15, Vector3(0.0, 0.0, sgn3 * 0.62)], [0.30, Vector3(0.0, 0.0, sgn3 * -0.15)], [0.45, Vector3(0.0, 0.0, sgn3 * 0.55)], [0.60, Vector3(0.0, 0.0, sgn3 * -0.15)]])
	for an in _arm_nodes:
		var sgn4: float = 1.0 if (an as Node3D).position.x > 0.0 else -1.0
		_track(a, "%s:rotation" % String((an as Node3D).name), [[0.0, Vector3(-0.12, 0.0, 0.0)], [0.30, Vector3(0.15, 0.0, sgn4 * 0.05)], [0.60, Vector3(-0.12, 0.0, 0.0)]])
	lib.add_animation("move", a)
	# ---------- attack
	a = Animation.new()
	a.length = 0.62
	a.loop_mode = Animation.LOOP_NONE
	if slime:
		_track(a, "Body:position", [[0.0, Vector3.ZERO], [0.20, Vector3(0.0, 0.14, -0.10)], [0.32, Vector3(0.0, 0.02, 0.42)], [0.46, Vector3(0.0, 0.04, 0.20)], [0.62, Vector3.ZERO]])
		_track(a, "Body:scale", [[0.0, Vector3.ONE], [0.20, Vector3(0.80, 1.26, 0.80)], [0.32, Vector3(1.26, 0.78, 1.26)], [0.62, Vector3.ONE]])
		_track(a, "Body:rotation", [[0.0, Vector3.ZERO], [0.20, Vector3(-0.28, 0.0, 0.0)], [0.32, Vector3(0.34, 0.0, 0.0)], [0.62, Vector3.ZERO]])
	else:
		_track(a, "Body:position", [[0.0, Vector3.ZERO], [0.18, Vector3(0.0, 0.12, -0.12)], [0.30, Vector3(0.0, -0.06, 0.34)], [0.46, Vector3(0.0, 0.0, 0.12)], [0.62, Vector3.ZERO]])
		_track(a, "Body:rotation", [[0.0, Vector3.ZERO], [0.18, Vector3(-0.26, 0.0, 0.0)], [0.30, Vector3(0.36, 0.0, 0.0)], [0.62, Vector3.ZERO]])
		_track(a, "Body:scale", [[0.0, Vector3.ONE], [0.18, Vector3(0.95, 1.04, 0.95)], [0.30, Vector3(1.09, 0.95, 1.09)], [0.62, Vector3.ONE]])
	for w in _wing_nodes:
		var sgn5: float = 1.0 if (w as Node3D).position.x > 0.0 else -1.0
		_track(a, "%s:rotation" % String((w as Node3D).name), [[0.0, Vector3.ZERO], [0.18, Vector3(0.0, 0.0, sgn5 * 0.68)], [0.30, Vector3(0.0, 0.0, sgn5 * -0.30)], [0.62, Vector3.ZERO]])
	for an in _arm_nodes:
		_track(a, "%s:rotation" % String((an as Node3D).name), [[0.0, Vector3.ZERO], [0.18, Vector3(0.62, 0.0, 0.0)], [0.30, Vector3(-1.30, 0.0, 0.0)], [0.46, Vector3(-0.82, 0.0, 0.0)], [0.62, Vector3.ZERO]])
	lib.add_animation("attack", a)
	# ---------- hurt
	a = Animation.new()
	a.length = 0.34
	a.loop_mode = Animation.LOOP_NONE
	_track(a, "Body:position", [[0.0, Vector3.ZERO], [0.08, Vector3(-0.14, 0.04, -0.08)], [0.20, Vector3(0.09, 0.0, 0.02)], [0.34, Vector3.ZERO]])
	_track(a, "Body:rotation", [[0.0, Vector3.ZERO], [0.08, Vector3(-0.12, 0.0, 0.26)], [0.20, Vector3(0.05, 0.0, -0.18)], [0.34, Vector3.ZERO]])
	_track(a, "Body:scale", [[0.0, Vector3.ONE], [0.08, Vector3(0.92, 0.96, 0.92)], [0.20, Vector3(1.04, 1.0, 1.04)], [0.34, Vector3.ONE]])
	lib.add_animation("hurt", a)
	# ---------- death
	a = Animation.new()
	a.length = 0.95
	a.loop_mode = Animation.LOOP_NONE
	if slime:
		_track(a, "Body:position", [[0.0, Vector3.ZERO], [0.35, Vector3(0.0, 0.05, 0.0)], [0.95, Vector3(0.0, -0.05, 0.0)]])
		_track(a, "Body:scale", [[0.0, Vector3.ONE], [0.25, Vector3(1.20, 0.72, 1.20)], [0.55, Vector3(1.35, 0.42, 1.35)], [0.95, Vector3(1.45, 0.10, 1.45)]])
		_track(a, "Body:rotation", [[0.0, Vector3.ZERO], [0.40, Vector3(0.0, 0.0, 0.20)], [0.95, Vector3(0.0, 0.0, 0.35)]])
	else:
		_track(a, "Body:position", [[0.0, Vector3.ZERO], [0.35, Vector3(0.0, 0.10, -0.06)], [0.70, Vector3(0.0, -0.20, -0.10)], [0.95, Vector3(0.0, -0.42, -0.12)]])
		_track(a, "Body:rotation", [[0.0, Vector3.ZERO], [0.35, Vector3(0.34, 0.0, 0.16)], [0.70, Vector3(1.10, 0.0, 0.24)], [0.95, Vector3(1.50, 0.0, 0.26)]])
		_track(a, "Body:scale", [[0.0, Vector3.ONE], [0.35, Vector3(1.02, 0.98, 1.02)], [0.95, Vector3(0.94, 0.86, 0.94)]])
	for w in _wing_nodes:
		var sgn6: float = 1.0 if (w as Node3D).position.x > 0.0 else -1.0
		_track(a, "%s:rotation" % String((w as Node3D).name), [[0.0, Vector3.ZERO], [0.45, Vector3(0.0, 0.0, sgn6 * -0.40)], [0.95, Vector3(0.0, 0.0, sgn6 * -0.85)]])
	for an in _arm_nodes:
		_track(a, "%s:rotation" % String((an as Node3D).name), [[0.0, Vector3.ZERO], [0.50, Vector3(0.30, 0.0, 0.0)], [0.95, Vector3(0.55, 0.0, 0.0)]])
	lib.add_animation("death", a)
	ap.add_animation_library("", lib)
