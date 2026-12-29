class_name HeroArt
extends RefCounted
## 主角专用高精度程序化建模（不继承素体网格，只复用素体骨架与动作库）
## 所有部件先在「静止 T 姿态 · 模型空间（脚底 y=0，面向 +Z）」里造型，再刚绑到对应骨骼：
##   rest_space(bone) 的 holder 用 inverse(骨骼静止全局变换) 把模型空间顶点转回骨骼局部，
##   BoneAttachment3D 随动作驱动，于是每块布料/护甲/发束都跟着正确骨骼运动。
## 配色沿用定稿：金色短发、猩红破围巾（围到嘴边、身后长飘带）、深蓝金边长风衣、旧皮带、祖传长剑。

var host: HeroModel
var _cache: Dictionary = {}

# ------------------------------ 定稿配色 ------------------------------
var C_SKIN := Color(0.935, 0.755, 0.625)
var C_SKIN_DK := Color(0.79, 0.585, 0.49)
var C_HAIR := Color(0.795, 0.535, 0.155)
var C_HAIR_HI := Color(0.955, 0.725, 0.29)
var C_HAIR_LO := Color(0.585, 0.375, 0.10)
var C_HAIR_DK := Color(0.36, 0.225, 0.065)
var C_COAT := Color(0.072, 0.094, 0.170)
var C_COAT_HI := Color(0.126, 0.162, 0.268)
var C_COAT_DK := Color(0.046, 0.058, 0.115)
var C_LINING := Color(0.205, 0.052, 0.072)
var C_GOLD := Color(0.585, 0.435, 0.19)
var C_GOLD_DK := Color(0.365, 0.265, 0.105)
var C_LEATHER := Color(0.325, 0.205, 0.122)
var C_LEATHER_DK := Color(0.185, 0.115, 0.072)
var C_BOOT := Color(0.232, 0.148, 0.092)
var C_TROUSER := Color(0.076, 0.090, 0.140)
var C_CRIMSON := Color(0.50, 0.058, 0.072)
var C_CRIMSON_HI := Color(0.665, 0.115, 0.105)
var C_CRIMSON_DK := Color(0.285, 0.032, 0.048)
var C_STEEL := Color(0.78, 0.82, 0.90)


func build(h: HeroModel) -> void:
	host = h
	_build_legs()
	_build_torso()
	_build_coat_tail()
	_build_arms()
	_build_head()
	_build_scarf()
	var hand := host._bone_attach("hand_r", "SwordHand")
	if hand != null:
		host._build_sword(hand, false)


# ================================================================ 基础工具

## 骨骼静止空间挂点：返回的 holder 局部坐标 = 模型静止空间坐标
func _rest(bone: String, attach_name: String, holder_name: String = "") -> Node3D:
	var ba := host._bone_attach(bone, attach_name)
	if ba == null:
		return null
	var bi: int = host.skeleton.find_bone(bone)
	var holder := Node3D.new()
	holder.name = holder_name if holder_name != "" else attach_name + "_Model"
	holder.transform = host.skeleton.get_bone_global_rest(bi).affine_inverse()
	ba.add_child(holder)
	return holder


func _m(col: Color, ink: float = 0.78, shade: float = 0.62, ink_w: float = 1.7, glow: float = 0.0, tint: Color = Color(0.56, 0.62, 0.86)) -> ShaderMaterial:
	var key := "%s|%.2f|%.2f|%.2f|%.2f|%s" % [col.to_html(false), ink, shade, ink_w, glow, tint.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var sm: ShaderMaterial
	if glow > 0.0:
		sm = host._make_emissive_mat(col, glow)
		sm.set_shader_parameter("ink", ink)
		sm.set_shader_parameter("ink_width", ink_w)
	else:
		var opts := {"ink": ink, "ink_width": ink_w, "shade_floor": shade, "shade_tint": tint}
		sm = host._make_mat(col, opts)
	_cache[key] = sm
	return sm


func _skin_mat() -> ShaderMaterial:
	return _m(C_SKIN, 0.62, 0.72, 2.0, 0.0, Color(0.76, 0.55, 0.48))


func _flat_mat(col: Color) -> ShaderMaterial:
	return _m(col, 0.0, 1.0, 1.7, 0.0, Color(1.0, 1.0, 1.0))


func _add(parent: Node3D, mesh: Mesh, mat: Material, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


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


func _blob(parent: Node3D, center: Vector3, radii: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 14, node_name: String = "") -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = segs
	sm.rings = maxi(segs / 2, 6)
	var mi := _add(parent, sm, mat, node_name)
	mi.position = center
	mi.rotation_degrees = rot_deg
	mi.scale = radii
	return mi


func _box_r(parent: Node3D, center: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := _add(parent, bm, mat, node_name)
	mi.position = center
	mi.rotation_degrees = rot_deg
	return mi


func _disc_r(parent: Node3D, center: Vector3, normal: Vector3, radius: float, mat: Material, node_name: String = "") -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.006
	cm.radial_segments = 16
	cm.rings = 1
	var mi := _add(parent, cm, mat, node_name)
	mi.position = center
	# CylinderMesh 轴为 Y，转到 normal 方向
	var up := Vector3.UP
	var nrm := normal.normalized()
	if absf(nrm.dot(up)) > 0.999:
		if nrm.y < 0.0:
			mi.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	else:
		var axis := up.cross(nrm).normalized()
		var ang := acos(clampf(up.dot(nrm), -1.0, 1.0))
		mi.transform = Transform3D(Basis(axis, ang), center)
	return mi


func _catmull(ctrl: Array, per_seg: int = 3) -> Array:
	var out: Array = []
	var n: int = ctrl.size()
	if n < 2:
		return ctrl.duplicate()
	for i in n - 1:
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, n - 1)]
		for k in per_seg:
			var t: float = float(k) / float(per_seg)
			var t2: float = t * t
			var t3: float = t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(ctrl[n - 1])
	return out


func _scalar_curve(vals: Array, per_seg: int) -> Array:
	var out: Array = []
	var n: int = vals.size()
	if n < 2:
		return vals.duplicate()
	for i in n - 1:
		var v0: float = float(vals[maxi(i - 1, 0)])
		var v1: float = float(vals[i])
		var v2: float = float(vals[i + 1])
		var v3: float = float(vals[mini(i + 2, n - 1)])
		for k in per_seg:
			var t: float = float(k) / float(per_seg)
			var t2: float = t * t
			var t3: float = t2 * t
			out.append(0.5 * ((2.0 * v1) + (-v0 + v2) * t + (2.0 * v0 - 5.0 * v1 + 4.0 * v2 - v3) * t2 + (-v0 + 3.0 * v1 - 3.0 * v2 + v3) * t3))
	out.append(float(vals[n - 1]))
	return out


## 沿路径的椭圆截面管（smooth normals）。side_ref 为截面宽半径 ra 的方向；rb 为另一轴。
## fold_amp > 0 时沿圆周加细褶；闭合路径设 closed=true。
func _tube_mesh(path: Array, ra: Array, rb: Array, side_ref: Vector3, sides: int = 12, cap: bool = true, closed: bool = false, fold_amp: float = 0.0, fold_n: float = 5.0, fold_phase: float = 0.0, fold_twist: float = 3.0) -> ArrayMesh:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var n: int = path.size()
	for i in n:
		var c: Vector3 = path[i]
		var t: Vector3
		if closed:
			t = ((path[(i + 1) % n] as Vector3) - (path[(i - 1 + n) % n] as Vector3)).normalized()
		else:
			t = ((path[mini(i + 1, n - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var w: Vector3 = side_ref - t * side_ref.dot(t)
		if w.length_squared() < 1e-8:
			w = Vector3.RIGHT - t * Vector3.RIGHT.dot(t)
		w = w.normalized()
		var d: Vector3 = t.cross(w).normalized()
		var f: float = float(i) / float(maxi(n - 1, 1))
		for j in sides:
			var a: float = TAU * float(j) / float(sides)
			var m: float = 1.0
			if fold_amp > 0.0:
				m += fold_amp * sin(a * fold_n + f * fold_twist + fold_phase) * (0.35 + 0.65 * sin(f * PI))
			verts.append(c + w * (cos(a) * float(ra[i]) * m) + d * (sin(a) * float(rb[i]) * m))
	var segs: int = n if closed else n - 1
	for i in segs:
		var i2: int = (i + 1) % n
		for j in sides:
			var j2: int = (j + 1) % sides
			var a0: int = i * sides + j
			var a1: int = i * sides + j2
			var b0: int = i2 * sides + j
			var b1: int = i2 * sides + j2
			idx.append_array([a0, a1, b0, a1, b1, b0])
	if cap and not closed:
		var c0: int = verts.size()
		verts.append(path[0])
		var t0: Vector3 = ((path[1] as Vector3) - (path[0] as Vector3)).normalized()
		for j in sides:
			idx.append_array([c0, (j + 1) % sides, j])
		var c1: int = verts.size()
		verts.append(path[n - 1])
		var t1: Vector3 = ((path[n - 1] as Vector3) - (path[n - 2] as Vector3)).normalized()
		var base: int = (n - 1) * sides
		for j in sides:
			idx.append_array([c1, base + j, base + (j + 1) % sides])
	return _make_mesh(verts, idx)


## 扁平带脊的曲面束（头发、布带、刀条）：沿 ctrl 平滑路径，参考中心 ref_center 决定厚度朝外方向
func _lock_mesh(ctrl: Array, widths_ctrl: Array, thick: float = 0.38, ref_center: Variant = null, ref_fixed: Vector3 = Vector3.ZERO, per_seg: int = 3, section: int = 10) -> ArrayMesh:
	var pts: Array = _catmull(ctrl, per_seg)
	var ws: Array = _scalar_curve(widths_ctrl, per_seg)
	var n: int = pts.size()
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	# 截面：CCW（u 宽, v 厚），单位宽/厚
	var sec: Array = []
	if section == 10:
		sec = [Vector2(0.50, 0.0), Vector2(0.38, 0.40), Vector2(0.19, 0.80), Vector2(0.0, 1.0), Vector2(-0.19, 0.80), Vector2(-0.38, 0.40), Vector2(-0.50, 0.0), Vector2(-0.30, -0.34), Vector2(0.0, -0.46), Vector2(0.30, -0.34)]
	else:
		for j in section:
			var a: float = TAU * float(j) / float(section)
			sec.append(Vector2(cos(a) * 0.5, sin(a) * 0.5))
	var sc: int = sec.size()
	for i in n:
		var p: Vector3 = pts[i]
		var t: Vector3 = ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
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
		var w: float = maxf(float(ws[i]), 0.003)
		for sv in sec:
			verts.append(p + wdir * (sv.x * w) + tdir * (sv.y * thick * w))
	for i in n - 1:
		for j in sc:
			var j2: int = (j + 1) % sc
			var a0: int = i * sc + j
			var a1: int = i * sc + j2
			var b0: int = (i + 1) * sc + j
			var b1: int = (i + 1) * sc + j2
			idx.append_array([a0, a1, b0, a1, b1, b0])
	# 两端封口
	var c0i: int = verts.size()
	verts.append(pts[0])
	for j in sc:
		idx.append_array([c0i, (j + 1) % sc, j])
	var c1i: int = verts.size()
	verts.append(pts[n - 1])
	var base: int = (n - 1) * sc
	for j in sc:
		idx.append_array([c1i, base + j, base + (j + 1) % sc])
	return _make_mesh(verts, idx)


## 环形布卷（围巾）：带波浪褶皱的闭合粗管，中心略偏移并可按角度抬高/压低
func _coil_mesh(center: Vector3, rx: float, rz: float, tube_w: float, tube_h: float, fold_n: int = 5, fold_amp: float = 0.18, phase: float = 0.0, segs: int = 44, tube_segs: int = 10, tilt_x: float = 0.0, wave_y: float = 0.014, slant: float = 0.0) -> ArrayMesh:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in segs:
		var th: float = TAU * float(i) / float(segs)
		var c := Vector3(center.x + cos(th) * rx, center.y + sin(th * 2.0 + phase) * wave_y + sin(th) * slant, center.z + sin(th) * rz)
		# 局部环面截面：径向 + 竖直
		var radial := Vector3(cos(th), 0.0, sin(th)).normalized()
		var upv := Vector3.UP
		# 绕 X 倾斜（前高后低/前低后高）
		var py: float = c.y
		var pz: float = c.z
		c = Vector3(c.x, py * cos(tilt_x) - pz * sin(tilt_x) + center.y * (1.0 - cos(tilt_x)) + center.z * sin(tilt_x), py * sin(tilt_x) + pz * cos(tilt_x) + center.z * (1.0 - cos(tilt_x)) - center.y * sin(tilt_x))
		var fold: float = 1.0 + fold_amp * sin(th * float(fold_n) + phase) + fold_amp * 0.45 * sin(th * float(fold_n + 3) + phase * 1.7)
		for j in tube_segs:
			var a: float = TAU * float(j) / float(tube_segs)
			var p: Vector3 = c + radial * (cos(a) * tube_w * fold) + upv * (sin(a) * tube_h * (0.85 + 0.15 * fold))
			verts.append(p)
	for i in segs:
		var i2: int = (i + 1) % segs
		for j in tube_segs:
			var j2: int = (j + 1) % tube_segs
			var a0: int = i * tube_segs + j
			var a1: int = i * tube_segs + j2
			var b0: int = i2 * tube_segs + j
			var b1: int = i2 * tube_segs + j2
			idx.append_array([a0, b0, a1, a1, b0, b1])
	return _make_mesh(verts, idx)


## 椭圆截面围带（腰带/靴带/臂带）：轴沿 Y，矩形截面
func _band_mesh(center: Vector3, rx: float, rz: float, h: float, thick: float, segs: int = 28, slope_x: float = 0.0) -> ArrayMesh:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var sec: Array = [Vector2(0.0, h * 0.5), Vector2(-thick, h * 0.5), Vector2(-thick, -h * 0.5), Vector2(0.0, -h * 0.5)]
	# 4 个截面点：外上、内上、内下、外下（CCW 绕切向 t）→ 用外表面平滑即可
	for i in segs:
		var th: float = TAU * float(i) / float(segs)
		var c := Vector3(center.x + cos(th) * rx, center.y + sin(th) * slope_x, center.z + sin(th) * rz)
		var radial := Vector3(cos(th), 0.0, sin(th)).normalized()
		for sv in sec:
			verts.append(c + radial * float(sv.x) + Vector3.UP * float(sv.y))
	var ns: int = 4
	for i in segs:
		var i2: int = (i + 1) % segs
		for j in ns:
			var j2: int = (j + 1) % ns
			var a0: int = i * ns + j
			var a1: int = i * ns + j2
			var b0: int = i2 * ns + j
			var b1: int = i2 * ns + j2
			idx.append_array([a0, b0, a1, a1, b0, b1])
	return _make_mesh(verts, idx)


# ================================================================ 腿 / 靴

func _build_legs() -> void:
	for side in ["l", "r"]:
		var sx: float = 1.0 if side == "l" else -1.0
		# ---------- 大腿（深色长裤，藏在大衣下，前襟开口可见）----------
		var th := _rest("thigh_" + side, "Thigh_" + side)
		if th != null:
			var x: float = sx * 0.114
			var path: Array = [
				Vector3(x * 0.99, 1.02, -0.032), Vector3(x, 0.93, -0.030), Vector3(x, 0.78, -0.026),
				Vector3(x, 0.66, -0.028), Vector3(sx * 0.114, 0.56, -0.032),
			]
			var ra: Array = [0.102, 0.097, 0.085, 0.075, 0.066]
			var rb: Array = [0.112, 0.107, 0.094, 0.082, 0.071]
			var m: ArrayMesh = _tube_mesh(path, ra, rb, Vector3.RIGHT, 16, true, false, 0.022, 5.0, 0.3)
			_add(th, m, _m(C_TROUSER, 0.78, 0.58, 1.9))
			# 裤侧缝线（细暗金线，从髋外侧到膝）
			var seam: Array = [Vector3(x + sx * 0.102, 0.95, -0.032), Vector3(x + sx * 0.094, 0.80, -0.028), Vector3(x + sx * 0.076, 0.62, -0.030)]
			_add(th, _lock_mesh(seam, [0.010, 0.010, 0.008], 0.5, null, Vector3(sx, 0.0, 0.0)), _m(C_COAT_HI, 0.6, 0.62))
			# 左大腿绑带 + 铜扣（细节）
			if side == "r":
				_add(th, _band_mesh(Vector3(x, 0.735, -0.026), 0.077, 0.086, 0.036, 0.014, 24, 0.004), _m(C_LEATHER_DK, 0.8, 0.6))
				_box_r(th, Vector3(x + sx * 0.068, 0.735, 0.040), Vector3(0.036, 0.042, 0.022), _m(C_GOLD, 0.62, 0.68), Vector3(0.0, 0.0, 4.0))
				_box_r(th, Vector3(x + sx * 0.080, 0.735, 0.030), Vector3(0.020, 0.026, 0.010), _m(C_LEATHER_DK, 0.7, 0.55))
		# ---------- 小腿：高筒皮靴 + 翻折靴口 + 护膝 + 绑带 ----------
		var ca := _rest("calf_" + side, "Calf_" + side)
		if ca != null:
			var x2: float = sx * 0.114
			var bpath: Array = [
				Vector3(x2, 0.565, -0.034), Vector3(x2, 0.48, -0.037), Vector3(x2, 0.36, -0.044),
				Vector3(x2, 0.24, -0.054), Vector3(x2, 0.15, -0.064), Vector3(x2, 0.085, -0.072),
			]
			var bra: Array = [0.074, 0.075, 0.070, 0.062, 0.055, 0.052]
			var brb: Array = [0.084, 0.085, 0.079, 0.070, 0.063, 0.060]
			_add(ca, _tube_mesh(bpath, bra, brb, Vector3.RIGHT, 16, true, false, 0.018, 5.0, 1.1), _m(C_BOOT, 0.8, 0.62, 1.8))
			# 靴筒翻口（外翻一圈，带金边）
			var cuff: Array = [Vector3(x2, 0.585, -0.032), Vector3(x2, 0.545, -0.034), Vector3(x2, 0.505, -0.036), Vector3(x2, 0.485, -0.037)]
			_add(ca, _tube_mesh(cuff, [0.084, 0.090, 0.087, 0.078], [0.094, 0.100, 0.096, 0.088], Vector3.RIGHT, 18, true, false, 0.015, 6.0, 0.4), _m(C_LEATHER, 0.8, 0.62))
			_add(ca, _band_mesh(Vector3(x2, 0.494, -0.037), 0.086, 0.095, 0.016, 0.010, 28, 0.0), _m(C_GOLD, 0.66, 0.68))
			# 护膝：皮革圆顶 + 金属棱 + 金铆钉（挂在小腿骨上端，跟小腿走）
			_blob(ca, Vector3(x2, 0.555, 0.024), Vector3(0.074, 0.078, 0.070), _m(C_LEATHER_DK, 0.8, 0.6), Vector3(12.0, 0.0, 0.0), 14)
			_blob(ca, Vector3(x2, 0.562, 0.066), Vector3(0.046, 0.052, 0.036), _m(C_LEATHER, 0.78, 0.64), Vector3(12.0, 0.0, 0.0), 12)
			_blob(ca, Vector3(x2, 0.566, 0.098), Vector3(0.016, 0.016, 0.012), _m(C_GOLD, 0.62, 0.72), Vector3.ZERO, 10)
			# 胫前皮甲条 + 三道绑带 + 铜扣
			var strip: Array = [Vector3(x2, 0.48, 0.038), Vector3(x2, 0.38, 0.031), Vector3(x2, 0.26, 0.015), Vector3(x2, 0.17, 0.000)]
			_add(ca, _lock_mesh(strip, [0.034, 0.038, 0.034, 0.028], 0.55, null, Vector3(0.0, 0.0, 1.0)), _m(C_BOOT.lightened(0.10), 0.78, 0.64))
			for sy in [0.415, 0.325, 0.235]:
				var zf: float = lerpf(-0.04, -0.058, (0.415 - float(sy)) / 0.18)
				_add(ca, _band_mesh(Vector3(x2, float(sy), zf), 0.074, 0.084, 0.026, 0.010, 24, 0.0), _m(C_LEATHER_DK, 0.8, 0.58))
				_box_r(ca, Vector3(x2 + sx * 0.062, float(sy), zf + 0.042), Vector3(0.030, 0.032, 0.020), _m(C_GOLD, 0.62, 0.7), Vector3(0.0, 0.0, 0.0))
			# 靴踝压线
			_add(ca, _band_mesh(Vector3(x2, 0.098, -0.070), 0.052, 0.060, 0.032, 0.010, 22, 0.0), _m(C_LEATHER_DK, 0.8, 0.58))
		# ---------- 脚 / 靴头（挂 foot 骨，尖头骑士靴）----------
		var ft := _rest("foot_" + side, "Foot_" + side)
		if ft != null:
			var fx: float = sx * 0.114
			var fpath: Array = [
				Vector3(fx, 0.060, -0.128), Vector3(fx, 0.066, -0.085), Vector3(fx, 0.064, -0.020),
				Vector3(fx, 0.056, 0.050), Vector3(fx, 0.045, 0.115), Vector3(fx, 0.038, 0.170),
				Vector3(fx, 0.040, 0.208),
			]
			var fra: Array = [0.042, 0.058, 0.061, 0.053, 0.042, 0.030, 0.014]
			var frb: Array = [0.045, 0.055, 0.058, 0.057, 0.050, 0.036, 0.017]
			_add(ft, _tube_mesh(fpath, fra, frb, Vector3.UP, 16, true, false), _m(C_BOOT, 0.8, 0.62, 1.8))
			# 鞋底（深色，略宽）
			var spath: Array = []
			var sra: Array = []
			var srb: Array = []
			for i in fpath.size():
				var p: Vector3 = fpath[i]
				spath.append(Vector3(p.x, maxf(p.y - 0.052, 0.012), p.z))
				sra.append(maxf(float(fra[i]) * 0.38, 0.010))
				srb.append(float(frb[i]) * 1.04)
			_add(ft, _tube_mesh(spath, sra, srb, Vector3.UP, 12, true, false), _m(C_LEATHER_DK, 0.82, 0.5))
			# 鞋跟块 + 鞋头金属包片 + 踝部搭扣皮带
			_box_r(ft, Vector3(fx, 0.026, -0.094), Vector3(0.064, 0.052, 0.064), _m(C_LEATHER_DK, 0.8, 0.52))
			_blob(ft, Vector3(fx, 0.043, 0.194), Vector3(0.034, 0.033, 0.046), _m(C_GOLD_DK, 0.7, 0.66), Vector3.ZERO, 12)
			_add(ft, _band_mesh(Vector3(fx, 0.086, -0.070), 0.061, 0.068, 0.026, 0.012, 22, 0.0), _m(C_LEATHER_DK, 0.8, 0.56))
			_box_r(ft, Vector3(fx + sx * 0.048, 0.088, -0.052), Vector3(0.026, 0.026, 0.018), _m(C_GOLD, 0.62, 0.7))
			# 脚背皮带
			_box_r(ft, Vector3(fx, 0.104, 0.028), Vector3(0.074, 0.018, 0.036), _m(C_LEATHER_DK, 0.8, 0.56), Vector3(-16.0, 0.0, 0.0))
			_box_r(ft, Vector3(fx + sx * 0.036, 0.102, 0.028), Vector3(0.022, 0.024, 0.026), _m(C_GOLD, 0.62, 0.7), Vector3(-16.0, 0.0, 0.0))


# ================================================================ 躯干 / 风衣上身

func _shell_rows() -> Array:
	# [y, rx, rz, cz, gap_deg]（从下往上：衣摆上沿 → 立领下）
	return [
		[1.012, 0.164, 0.118, 0.000, 30.0],
		[1.075, 0.150, 0.108, 0.000, 22.0],
		[1.155, 0.158, 0.112, 0.003, 20.0],
		[1.255, 0.182, 0.126, 0.006, 24.0],
		[1.355, 0.207, 0.140, 0.008, 32.0],
		[1.440, 0.226, 0.138, 0.002, 42.0],
		[1.498, 0.202, 0.120, -0.004, 52.0],
		[1.532, 0.142, 0.102, -0.006, 66.0],
	]


func _shell_point(row: Array, frac: float) -> Vector3:
	# frac 0..1 沿开口边缘从左前 → 绕过左/后/右 → 右前
	var gap: float = deg_to_rad(float(row[4]))
	var a0: float = PI * 0.5 + gap * 0.5
	var a1: float = PI * 0.5 + TAU - gap * 0.5
	var a: float = lerpf(a0, a1, frac)
	return Vector3(cos(a) * float(row[1]), float(row[0]), float(row[3]) + sin(a) * float(row[2]))


func _open_shell_mesh(rows: Array, cols: int = 28) -> ArrayMesh:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var nr: int = rows.size()
	for r in nr:
		var row: Array = rows[r]
		for c in cols + 1:
			verts.append(_shell_point(row, float(c) / float(cols)))
	for r in nr - 1:
		for c in cols:
			var a: int = r * (cols + 1) + c
			var b: int = a + 1
			var d: int = (r + 1) * (cols + 1) + c
			var e: int = d + 1
			idx.append_array([a, b, d, b, e, d])
	return _make_mesh(verts, idx)


func _build_torso() -> void:
	var chest := _rest("spine_03", "ChestBody", "ChestModel")
	if chest == null:
		return
	var rows: Array = _shell_rows()
	# ---------- 内搭深色立领短衫（封闭椭圆筒，V 口里露出的内层）----------
	var vest_path: Array = []
	var vest_ra: Array = []
	var vest_rb: Array = []
	for row in rows:
		vest_path.append(Vector3(0.0, float(row[0]), float(row[3])))
		vest_ra.append(float(row[1]) - 0.016)
		vest_rb.append(float(row[2]) - 0.014)
	_add(chest, _tube_mesh(vest_path, vest_ra, vest_rb, Vector3.RIGHT, 24, true, false), _m(Color(0.040, 0.046, 0.070), 0.78, 0.58, 2.0))
	# 内搭中线铜扣 / 领口扣
	for by in [1.11, 1.19, 1.27, 1.345]:
		var zf: float = 0.108 + (float(by) - 1.08) * 0.10
		_blob(chest, Vector3(0.0, float(by), zf), Vector3(0.014, 0.014, 0.010), _m(C_GOLD, 0.62, 0.72), Vector3.ZERO, 10)
	# 内搭胸口的暗红领巾结（V 口里的呼应色）
	_add(chest, _lock_mesh([Vector3(0.0, 1.395, 0.128), Vector3(0.014, 1.335, 0.139), Vector3(0.012, 1.265, 0.134)], [0.060, 0.055, 0.030], 0.34, null, Vector3(0.1, 0.1, 1.0)), _m(C_CRIMSON_DK, 0.76, 0.6))
	# ---------- 风衣外壳（开襟，前襟金边 + 前襟折边）----------
	_add(chest, _open_shell_mesh(rows, 30), _m(C_COAT_HI, 0.82, 0.62, 1.8), "CoatTorso")
	# 前襟折边（开襟两侧往外翻出的布边）：沿两列边缘向外偏移的窄条
	for side in [0.0, 1.0]:
		var edge_pts: Array = []
		var edge_w: Array = []
		for r in range(rows.size() - 1, 0, -2):
			var p: Vector3 = _shell_point(rows[r], side)
			# 沿边缘切线略向外
			var p2: Vector3 = _shell_point(rows[r], 0.06 if side < 0.5 else 0.94)
			var d: Vector3 = (p2 - p).normalized()
			edge_pts.append(p + d * 0.008)
			edge_w.append(0.030)
		_add(chest, _lock_mesh(edge_pts, edge_w, 0.22, Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.15, 1.0)), _m(C_COAT, 0.82, 0.6, 1.8))
		# 前襟金边滚条（圆条）
		var edge_line: Array = []
		var ra_l: Array = []
		var rb_l: Array = []
		for r in rows.size():
			var p: Vector3 = _shell_point(rows[rows.size() - 1 - r], side)
			edge_line.append(p + Vector3(0.0, 0.0, 0.006))
			ra_l.append(0.0095)
			rb_l.append(0.0095)
		_add(chest, _tube_mesh(edge_line, ra_l, rb_l, Vector3.RIGHT, 8, true, false), _m(C_GOLD, 0.68, 0.7))
	# ---------- 翻领（左右各一片，从颈侧斜扣到胸口的驳头）----------
	for sx in [-1.0, 1.0]:
		var lap_pts: Array = [
			Vector3(sx * 0.072, 1.505, 0.070), Vector3(sx * 0.105, 1.448, 0.108),
			Vector3(sx * 0.118, 1.378, 0.132), Vector3(sx * 0.086, 1.318, 0.140),
		]
		_add(chest, _lock_mesh(lap_pts, [0.060, 0.086, 0.082, 0.036], 0.16, null, Vector3(sx * 0.35, 0.15, 1.0)), _m(C_COAT_HI, 0.82, 0.64, 1.8))
		# 驳头金边（外缘）
		var lap_edge: Array = [
			Vector3(sx * 0.104, 1.482, 0.082), Vector3(sx * 0.142, 1.432, 0.112),
			Vector3(sx * 0.150, 1.368, 0.130), Vector3(sx * 0.112, 1.312, 0.140),
		]
		_add(chest, _tube_mesh(lap_edge, [0.008, 0.009, 0.009, 0.007], [0.007, 0.008, 0.008, 0.006], Vector3.RIGHT, 8, true, false), _m(C_GOLD, 0.66, 0.7))
		# 驳领缺口（小三角折叠）
		_add(chest, _lock_mesh([Vector3(sx * 0.10, 1.452, 0.102), Vector3(sx * 0.158, 1.425, 0.104), Vector3(sx * 0.132, 1.395, 0.126)], [0.026, 0.036, 0.018], 0.20, null, Vector3(sx * 0.5, 0.1, 0.9)), _m(C_COAT, 0.82, 0.6))
	# 风衣双排金扣（右前襟一列，3 颗）
	for bi in 3:
		var by2: float = 1.245 - float(bi) * 0.066
		_blob(chest, Vector3(0.086, by2, 0.128 - float(bi) * 0.006), Vector3(0.013, 0.013, 0.010), _m(C_GOLD, 0.6, 0.74), Vector3.ZERO, 12)
	# ---------- 后腰半腰带 + 两颗扣（经典风衣后背细节）+ 背中缝 ----------
	var back_pts: Array = []
	for i in 3:
		var a: float = -PI * 0.5 + (float(i) - 1.0) * 0.22
		back_pts.append(Vector3(cos(a) * 0.156, 1.105, sin(a) * 0.112 - 0.002))
	_add(chest, _lock_mesh(back_pts, [0.042, 0.048, 0.042], 0.22, null, Vector3(0.0, 0.0, -1.0)), _m(C_COAT, 0.82, 0.6))
	for sx in [-1.0, 1.0]:
		_blob(chest, Vector3(sx * 0.072, 1.105, -0.110), Vector3(0.016, 0.016, 0.012), _m(C_GOLD, 0.62, 0.72), Vector3.ZERO, 12)
	_add(chest, _lock_mesh([Vector3(0.0, 1.46, -0.132), Vector3(0.0, 1.35, -0.146), Vector3(0.0, 1.20, -0.118)], [0.012, 0.012, 0.010], 0.4, null, Vector3(0.0, 0.0, -1.0)), _m(C_COAT_DK, 0.6, 0.6))
	# ---------- 立领（后颈竖起、前口敞开，带金边）----------
	var col_rows: Array = [
		[1.495, 0.148, 0.112, -0.004, 92.0],
		[1.535, 0.135, 0.108, -0.010, 88.0],
		[1.585, 0.130, 0.108, -0.016, 86.0],
		[1.615, 0.142, 0.118, -0.020, 84.0],
	]
	_add(chest, _open_shell_mesh(col_rows, 22), _m(C_COAT, 0.82, 0.62, 1.8))
	# 立领上沿金边
	var collar_rim: Array = []
	for c in 17:
		collar_rim.append(_shell_point(col_rows[3], float(c) / 16.0) + Vector3(0.0, 0.004, 0.0))
	var cr_a: Array = []
	var cr_b: Array = []
	for i in collar_rim.size():
		cr_a.append(0.0085)
		cr_b.append(0.0075)
	_add(chest, _tube_mesh(collar_rim, cr_a, cr_b, Vector3.UP, 8, true, false), _m(C_GOLD, 0.68, 0.7))
	# 立领前面两颗小铜扣
	for sx in [-1.0, 1.0]:
		_blob(chest, Vector3(sx * 0.056, 1.552, 0.096), Vector3(0.012, 0.012, 0.010), _m(C_GOLD, 0.62, 0.72), Vector3.ZERO, 10)
	# ---------- 肩袢（搭在肩顶的肩章带 + 金扣，挂胸骨）----------
	for sx in [-1.0, 1.0]:
		var ep: Array = [
			Vector3(sx * 0.118, 1.512, -0.020), Vector3(sx * 0.160, 1.532, -0.030),
			Vector3(sx * 0.215, 1.528, -0.042), Vector3(sx * 0.258, 1.502, -0.052),
		]
		_add(chest, _lock_mesh(ep, [0.050, 0.062, 0.060, 0.044], 0.20, null, Vector3(0.0, 1.0, 0.12)), _m(C_COAT_HI, 0.82, 0.64, 1.8))
		_blob(chest, Vector3(sx * 0.132, 1.522, -0.022), Vector3(0.014, 0.012, 0.014), _m(C_GOLD, 0.62, 0.72), Vector3.ZERO, 10)
	# ---------- 斜挎皮带 + 铜扣（从左肩到右腰，压在风衣外面）----------
	var strap: Array = [Vector3(-0.178, 1.475, 0.020), Vector3(-0.115, 1.385, 0.115), Vector3(-0.010, 1.265, 0.148), Vector3(0.090, 1.155, 0.130), Vector3(0.150, 1.090, 0.086)]
	_add(chest, _lock_mesh(strap, [0.040, 0.042, 0.044, 0.042, 0.038], 0.20, null, Vector3(0.0, 0.05, 1.0)), _m(C_LEATHER, 0.82, 0.62))
	# 皮带铜扣 + 铆钉 + 小皮袋
	_box_r(chest, Vector3(-0.098, 1.368, 0.132), Vector3(0.052, 0.046, 0.022), _m(C_GOLD, 0.62, 0.72), Vector3(0.0, 8.0, 40.0))
	_box_r(chest, Vector3(-0.098, 1.368, 0.142), Vector3(0.030, 0.024, 0.010), _m(C_LEATHER_DK, 0.7, 0.55), Vector3(0.0, 8.0, 40.0))
	_blob(chest, Vector3(-0.044, 1.300, 0.153), Vector3(0.010, 0.010, 0.007), _m(C_GOLD, 0.62, 0.70), Vector3.ZERO, 8)
	_blob(chest, Vector3(0.048, 1.208, 0.150), Vector3(0.010, 0.010, 0.007), _m(C_GOLD, 0.62, 0.70), Vector3.ZERO, 8)
	# 斜挎带上的搭扣皮环
	_box_r(chest, Vector3(-0.145, 1.422, 0.078), Vector3(0.052, 0.020, 0.030), _m(C_LEATHER_DK, 0.8, 0.56), Vector3(0.0, 10.0, 40.0))


# ================================================================ 风衣下摆（两片开襟长尾 + 内衬 + 金边）

func _tail_point(side: float, f: float, t: float, inner: float = 0.0) -> Vector3:
	# side=+1 左片（从正前左襟 → 左侧 → 后中开衩左缘），-1 右片
	# f: 0 腰 → 1 下摆；t: 0 前襟边 → 1 后中开衩边
	var gap_half: float = deg_to_rad(lerpf(21.0, 39.0, pow(f, 0.85)))
	var vent_half: float = deg_to_rad(4.5) * pow(f, 2.4)
	var a_front: float = PI * 0.5 - side * gap_half
	var a_back: float = -PI * 0.5 * side - side * vent_half if side > 0.0 else -PI * 0.5 + vent_half
	# 上面 a_back 对 side=-1: 绕到 3PI/2? 保持连续：右片从 PI/2+gap 增到 3PI/2 - vent
	if side > 0.0:
		a_back = -PI * 0.5 + vent_half
	else:
		a_back = 1.5 * PI - vent_half
	# 为了让两片参数同为 0..1 平滑，中间插值（左片角度递减，右片递增）
	var th: float = lerpf(a_front, a_back, t)
	var sway: float = lerpf(0.150, 0.398, pow(f, 0.88))
	var sway_z: float = lerpf(0.110, 0.300, pow(f, 0.88))
	var folds: float = 1.0 + f * (0.052 * sin(8.0 * th + side * 0.6) + 0.026 * sin(13.0 * th + 1.1 * side))
	var y_top: float = 1.055
	var y_bot: float = lerpf(0.505, 0.305, smoothstep(0.0, 1.0, t)) + 0.016 * sin(t * 23.0 + side * 1.7) * f
	y_bot = maxf(y_bot, 0.26)
	var y: float = lerpf(y_top, y_bot, pow(f, 1.04))
	var bulge_z: float = -0.055 * pow(f, 1.7) * (0.35 + 0.65 * t)
	var rx: float = (sway - inner) * folds
	var rz: float = (sway_z - inner * 0.85) * folds
	return Vector3(cos(th) * rx, y, bulge_z + sin(th) * rz)


func _tail_mesh(side: float, inner: float = 0.0) -> ArrayMesh:
	var cols: int = 26
	var rows: int = 10
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for r in rows + 1:
		var f: float = float(r) / float(rows)
		for c in cols + 1:
			var t: float = float(c) / float(cols)
			verts.append(_tail_point(side, f, t, inner))
	for r in rows:
		for c in cols:
			var a: int = r * (cols + 1) + c
			var b: int = a + 1
			var d: int = (r + 1) * (cols + 1) + c
			var e: int = d + 1
			if side > 0.0:
				idx.append_array([a, b, d, b, e, d])
			else:
				idx.append_array([a, d, b, b, d, e])
	return _make_mesh(verts, idx)


func _build_coat_tail() -> void:
	var pelvis := _rest("pelvis", "CoatTail", "CoatTailModel")
	if pelvis == null:
		return
	# 外层两片 + 内衬（暗酒红，开襟与后开衩里能看到）
	for side in [-1.0, 1.0]:
		var outer := _add(pelvis, _tail_mesh(side, 0.0), _m(C_COAT, 0.82, 0.64, 1.8), "CoatSkirt" if side > 0.0 else "CoatSkirt_R")
		outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_add(pelvis, _tail_mesh(side, 0.014), _m(C_LINING, 0.72, 0.66, 2.0))
		# 下摆金边滚条（沿底边）
		var hem_pts: Array = []
		var hem_ra: Array = []
		var hem_rb: Array = []
		for c in 17:
			var t: float = float(c) / 16.0
			var p: Vector3 = _tail_point(side, 1.0, t, 0.0)
			hem_pts.append(p + Vector3(0.0, 0.004, 0.0))
			hem_ra.append(0.0105)
			hem_rb.append(0.0105)
		_add(pelvis, _tube_mesh(hem_pts, hem_ra, hem_rb, Vector3.RIGHT, 8, true, false), _m(C_GOLD, 0.68, 0.72))
		# 内衬下摆暗金细边（透过开襟露出一点层次）
		var hem2: Array = []
		for c in 13:
			hem2.append(_tail_point(side, 0.985, float(c) / 12.0, 0.018) + Vector3(0.0, 0.006, 0.0))
		var h2a: Array = []
		var h2b: Array = []
		for i in hem2.size():
			h2a.append(0.006)
			h2b.append(0.006)
		_add(pelvis, _tube_mesh(hem2, h2a, h2b, Vector3.RIGHT, 6, true, false), _m(C_GOLD_DK, 0.66, 0.66))
		# 前襟竖向金边（从腰到下摆）+ 后开衩边金边
		var front_pts: Array = []
		var front_w: Array = []
		for r in 8:
			var f: float = float(r) / 7.0
			front_pts.append(_tail_point(side, f, 0.0, 0.0) + Vector3(0.0, 0.0, 0.004))
			front_w.append(0.010 + 0.004 * f)
		_add(pelvis, _tube_mesh(front_pts, front_w, front_w, Vector3.RIGHT, 8, true, false), _m(C_GOLD, 0.68, 0.72))
		var vent_pts: Array = []
		var vent_w: Array = []
		for r in 6:
			var f: float = 0.38 + 0.62 * float(r) / 5.0
			vent_pts.append(_tail_point(side, f, 1.0, 0.0) + Vector3(0.0, 0.0, 0.003))
			vent_w.append(0.0075)
		_add(pelvis, _tube_mesh(vent_pts, vent_w, vent_w, Vector3.RIGHT, 6, true, false), _m(C_GOLD_DK, 0.68, 0.7))
		# 下摆破旧感：两小段裂口 / 补丁
		if side > 0.0:
			var patch: Array = [_tail_point(side, 0.62, 0.55), _tail_point(side, 0.70, 0.55), _tail_point(side, 0.70, 0.68), _tail_point(side, 0.62, 0.68)]
			var pv := PackedVector3Array()
			var pi := PackedInt32Array()
			for pp in patch:
				pv.append((pp as Vector3) + Vector3(0.0, 0.0, 0.0))
			# 用小块皮补丁贴在侧面（略向外）
			var mid: Vector3 = ((patch[0] as Vector3) + (patch[2] as Vector3)) * 0.5
			var nrm: Vector3 = Vector3(mid.x, 0.0, mid.z).normalized()
			var pmi := _add(pelvis, _make_mesh(pv, PackedInt32Array([0, 1, 2, 0, 2, 3])), _m(C_COAT_HI, 0.8, 0.62))
			pmi.position = nrm * 0.006
	# ---------- 腰带 + 方扣 + 皮带尾 + 腰包（挂 pelvis，名 Belt 供自检）----------
	var belt := _add(pelvis, _band_mesh(Vector3(0.0, 1.070, 0.0), 0.158, 0.114, 0.062, 0.020, 36, 0.0), _m(C_LEATHER_DK, 0.82, 0.6, 1.7), "Belt")
	belt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# 腰带上下压边（细金线）
	_add(pelvis, _band_mesh(Vector3(0.0, 1.096, 0.0), 0.159, 0.115, 0.008, 0.018, 36), _m(C_GOLD_DK, 0.68, 0.68))
	# 大方扣（偏左前）+ 内框 + 扣针 + 皮带尾
	_box_r(pelvis, Vector3(-0.028, 1.070, 0.118), Vector3(0.070, 0.066, 0.026), _m(C_GOLD, 0.60, 0.74), Vector3(0.0, -8.0, 0.0))
	_box_r(pelvis, Vector3(-0.028, 1.070, 0.132), Vector3(0.040, 0.038, 0.012), _m(C_LEATHER_DK, 0.7, 0.56), Vector3(0.0, -8.0, 0.0))
	_box_r(pelvis, Vector3(-0.006, 1.070, 0.142), Vector3(0.048, 0.012, 0.012), _m(C_GOLD, 0.6, 0.72), Vector3(0.0, -8.0, 0.0))
	var tail_pts: Array = [Vector3(0.010, 1.048, 0.119), Vector3(0.070, 1.010, 0.124), Vector3(0.128, 0.955, 0.118)]
	_add(pelvis, _lock_mesh(tail_pts, [0.062, 0.056, 0.050], 0.16, null, Vector3(0.0, 0.05, 1.0)), _m(C_LEATHER, 0.82, 0.62))
	_box_r(pelvis, Vector3(0.050, 1.020, 0.137), Vector3(0.042, 0.016, 0.014), _m(C_GOLD, 0.64, 0.7), Vector3(0.0, 0.0, -32.0))
	# 右胯皮包（带翻盖 + 铜扣 + 缝线）
	var pouch_pts: Array = []
	var pouch := Node3D.new()
	pouch.name = "Pouch"
	pouch.position = Vector3(0.186, 0.985, 0.020)
	pouch.rotation_degrees = Vector3(0.0, 66.0, -4.0)
	pelvis.add_child(pouch)
	_blob(pouch, Vector3.ZERO, Vector3(0.072, 0.086, 0.046), _m(C_LEATHER, 0.82, 0.62), Vector3.ZERO, 14)
	_blob(pouch, Vector3(0.0, 0.034, 0.012), Vector3(0.077, 0.056, 0.048), _m(C_LEATHER_DK, 0.82, 0.58), Vector3.ZERO, 14)
	_blob(pouch, Vector3(0.0, -0.002, 0.044), Vector3(0.022, 0.022, 0.014), _m(C_GOLD, 0.6, 0.74), Vector3.ZERO, 10)
	_add(pouch, _band_mesh(Vector3(0.0, -0.030, 0.0), 0.070, 0.044, 0.012, 0.010, 20), _m(C_LEATHER_DK, 0.7, 0.55))
	# 左侧腰间挂的小卷轴 / 药瓶（细节：两个小圆筒）
	_add(pelvis, _tube_mesh([Vector3(-0.174, 1.020, 0.012), Vector3(-0.180, 0.955, 0.020)], [0.022, 0.020], [0.022, 0.020], Vector3.RIGHT, 10, true, false), _m(C_LINING, 0.76, 0.6))
	_add(pelvis, _band_mesh(Vector3(-0.177, 0.988, 0.016), 0.024, 0.024, 0.012, 0.008, 16), _m(C_GOLD_DK, 0.66, 0.66))
	_blob(pelvis, Vector3(-0.170, 1.030, 0.008), Vector3(0.020, 0.014, 0.020), _m(C_GOLD, 0.62, 0.7), Vector3.ZERO, 10)


# ================================================================ 手臂 / 袖 / 手套 / 肩甲

func _build_arms() -> void:
	for side in ["l", "r"]:
		var sx: float = 1.0 if side == "l" else -1.0
		# ---------- 上臂 + 肩头圆袖 ----------
		var ua := _rest("upperarm_" + side, "UpperArm_" + side)
		if ua != null:
			var y0: float = 1.456
			var z0: float = -0.064
			var path: Array = [
				Vector3(sx * 0.180, y0 + 0.018, z0 + 0.012), Vector3(sx * 0.215, y0 + 0.020, z0 + 0.008),
				Vector3(sx * 0.285, y0 + 0.012, z0 + 0.004), Vector3(sx * 0.365, y0 + 0.002, z0),
				Vector3(sx * 0.440, y0 - 0.006, z0 - 0.004), Vector3(sx * 0.492, y0 - 0.010, z0 - 0.006),
			]
			var ra: Array = [0.094, 0.096, 0.086, 0.076, 0.070, 0.066]
			var rb: Array = [0.102, 0.104, 0.094, 0.084, 0.076, 0.070]
			_add(ua, _tube_mesh(path, ra, rb, Vector3.UP, 18, true, false, 0.022, 6.0, 0.6), _m(C_COAT, 0.82, 0.62, 1.8))
			# 肩头圆袖大球（自然衔接胸肩）
			_blob(ua, Vector3(sx * 0.222, y0 + 0.020, z0 + 0.008), Vector3(0.090, 0.098, 0.102), _m(C_COAT_HI, 0.82, 0.64), Vector3.ZERO, 16)
			# 上臂外侧缝线 + 袖侧扣带
			var seam: Array = [Vector3(sx * 0.250, 1.540, -0.058), Vector3(sx * 0.330, 1.526, -0.060), Vector3(sx * 0.420, 1.506, -0.064)]
			_add(ua, _lock_mesh(seam, [0.014, 0.014, 0.012], 0.5, null, Vector3(0.0, 1.0, 0.1)), _m(C_COAT_HI, 0.8, 0.66))
			# 袖口卷边（肘上小翻边，给手臂分层）
			_add(ua, _tube_mesh([Vector3(sx * 0.448, y0 - 0.006, z0 - 0.004), Vector3(sx * 0.470, y0 - 0.008, z0 - 0.005), Vector3(sx * 0.492, y0 - 0.010, z0 - 0.006)], [0.074, 0.076, 0.072], [0.080, 0.082, 0.076], Vector3.UP, 16, true, false), _m(C_COAT_HI, 0.82, 0.64))
		# ---------- 前臂：袖管 + 翻折大袖口 + 皮护腕 ----------
		var fa := _rest("lowerarm_" + side, "LowerArm_" + side)
		if fa != null:
			var y1: float = 1.452
			var z1: float = -0.068
			var fpath: Array = [
				Vector3(sx * 0.440, y1 - 0.004, z1 - 0.002), Vector3(sx * 0.500, y1 - 0.002, z1),
				Vector3(sx * 0.570, y1, z1), Vector3(sx * 0.630, y1, z1),
				Vector3(sx * 0.688, y1, z1), Vector3(sx * 0.742, y1 + 0.001, z1),
			]
			var fra: Array = [0.069, 0.072, 0.068, 0.061, 0.064, 0.071]
			var frb: Array = [0.073, 0.076, 0.072, 0.064, 0.066, 0.073]
			_add(fa, _tube_mesh(fpath, fra, frb, Vector3.UP, 18, true, false, 0.024, 6.0, 1.9), _m(C_COAT, 0.82, 0.62, 1.8))
			# 肘部圆垫（深色，遮住肘关节）
			_blob(fa, Vector3(sx * 0.462, y1 - 0.005, z1), Vector3(0.074, 0.078, 0.080), _m(C_COAT, 0.82, 0.6), Vector3.ZERO, 14)
			# 翻折大袖口（两层 + 金边）
			_add(fa, _tube_mesh([Vector3(sx * 0.648, y1, z1), Vector3(sx * 0.690, y1, z1), Vector3(sx * 0.735, y1 + 0.001, z1), Vector3(sx * 0.752, y1 + 0.001, z1)], [0.075, 0.080, 0.083, 0.077], [0.078, 0.083, 0.086, 0.079], Vector3.UP, 18, true, false, 0.014, 6.0, 0.2), _m(C_COAT_HI, 0.82, 0.66))
			# 袖口金边（环）
			_add(fa, _band_axis_x(sx * 0.748, y1 + 0.001, z1, 0.084, 0.087, 0.013, 0.010), _m(C_GOLD, 0.66, 0.72))
			# 袖口内露出的扣带状装饰（两粒小扣）
			for bi in 2:
				_blob(fa, Vector3(sx * (0.690 + 0.032 * float(bi)), y1 + 0.076, z1 + 0.028), Vector3(0.013, 0.011, 0.013), _m(C_GOLD, 0.62, 0.72), Vector3.ZERO, 10)
			# 皮护腕（腕上两圈 + 铜扣）
			_add(fa, _tube_mesh([Vector3(sx * 0.576, y1, z1), Vector3(sx * 0.600, y1, z1), Vector3(sx * 0.640, y1, z1)], [0.070, 0.072, 0.070], [0.074, 0.075, 0.072], Vector3.UP, 16, true, false), _m(C_LEATHER_DK, 0.82, 0.58))
			_add(fa, _band_axis_x(sx * 0.582, y1, z1, 0.073, 0.077, 0.014, 0.008), _m(C_GOLD_DK, 0.66, 0.68))
			_add(fa, _band_axis_x(sx * 0.636, y1, z1, 0.071, 0.074, 0.014, 0.008), _m(C_GOLD_DK, 0.66, 0.68))
			_box_r(fa, Vector3(sx * 0.610, y1 + 0.050, z1 + 0.062), Vector3(0.030, 0.030, 0.020), _m(C_GOLD, 0.62, 0.72), Vector3(0.0, 0.0, 0.0))
		# ---------- 手套（握拳/自然手，带指节护片）----------
		var ha := _rest("hand_" + side, "Glove_" + side)
		if ha != null:
			_build_glove(ha, sx, side == "r")
		# ---------- 肩甲式披肩皮片（叠在圆袖外上侧，护肩 + 金边 + 铆钉，挂上臂）----------
		if ua != null:
			var cap_pts: Array = [
				Vector3(sx * 0.168, 1.540, -0.036), Vector3(sx * 0.214, 1.556, -0.040),
				Vector3(sx * 0.268, 1.535, -0.052), Vector3(sx * 0.305, 1.492, -0.062),
			]
			_add(ua, _lock_mesh(cap_pts, [0.058, 0.074, 0.072, 0.050], 0.22, null, Vector3(0.0, 1.0, 0.10)), _m(C_COAT_HI, 0.82, 0.66))
			var cap_edge: Array = [Vector3(sx * 0.270, 1.570, -0.048), Vector3(sx * 0.312, 1.532, -0.060)]
			_add(ua, _tube_mesh(cap_edge, [0.009, 0.008], [0.008, 0.007], Vector3.RIGHT, 8, true, false), _m(C_GOLD, 0.66, 0.72))
			_blob(ua, Vector3(sx * 0.246, 1.574, -0.044), Vector3(0.015, 0.012, 0.015), _m(C_GOLD, 0.62, 0.72), Vector3.ZERO, 10)


## 沿 X 轴的小圆环/带（绕手臂）
func _band_axis_x(x: float, cy: float, cz: float, ry: float, rz: float, h: float, thick: float, segs: int = 22) -> ArrayMesh:
	# 生成垂直于 X 轴的椭圆带：把 _band_mesh 的 Y 轴旋转到 X
	var m: ArrayMesh = _band_mesh(Vector3.ZERO, ry, rz, h, thick, segs)
	# 变换顶点：band 的 Y→X，X→Y，Z→Z（反射需翻面；简单手动重建）
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var sec: Array = [Vector2(0.0, h * 0.5), Vector2(-thick, h * 0.5), Vector2(-thick, -h * 0.5), Vector2(0.0, -h * 0.5)]
	for i in segs:
		var th: float = TAU * float(i) / float(segs)
		var dy: float = cos(th) * ry
		var dz: float = sin(th) * rz
		for sv in sec:
			var radial: float = cos(th) * float(sv.x)
			verts.append(Vector3(x + float(sv.y), cy + dy + radial * cos(th), cz + dz + radial * sin(th)))
	for i in segs:
		var i2: int = (i + 1) % segs
		for j in 4:
			var j2: int = (j + 1) % 4
			var a0: int = i * 4 + j
			var a1: int = i * 4 + j2
			var b0: int = i2 * 4 + j
			var b1: int = i2 * 4 + j2
			idx.append_array([a0, a1, b0, a1, b1, b0])
	return _make_mesh(verts, idx)


func _build_glove(parent: Node3D, sx: float, gripping: bool) -> void:
	var y0: float = 1.456
	var z0: float = -0.065
	var M := _m(C_LEATHER_DK, 0.82, 0.6, 1.8)
	var M2 := _m(C_LEATHER, 0.82, 0.62, 1.8)
	# 腕口护圈（金边 + 铆钉）
	_add(parent, _band_axis_x(sx * 0.752, y0, z0, 0.060, 0.062, 0.034, 0.012), M2)
	_add(parent, _band_axis_x(sx * 0.770, y0, z0, 0.058, 0.060, 0.010, 0.010), _m(C_GOLD, 0.64, 0.72))
	# 手掌
	var pc := Vector3(sx * 0.806, y0, z0 + 0.002)
	_blob(parent, pc, Vector3(0.050, 0.048, 0.042), M, Vector3.ZERO, 14)
	# 手背护片 + 铜钉
	_blob(parent, Vector3(sx * 0.806, y0 + 0.021, z0 + 0.006), Vector3(0.042, 0.026, 0.040), M2, Vector3.ZERO, 12)
	for k in 3:
		_blob(parent, Vector3(sx * (0.786 + 0.020 * float(k)), y0 + 0.044, z0 + 0.006), Vector3(0.010, 0.008, 0.010), _m(C_GOLD, 0.62, 0.72), Vector3.ZERO, 8)
	if gripping:
		# 握剑拳：四指从手背绕过前侧卷成环，拇指压在剑柄内侧
		for k in 4:
			var fy: float = y0 - 0.036 + 0.024 * float(k)
			var fz: float = z0 + 0.036 - 0.006 * absf(float(k) - 1.5)
			_blob(parent, Vector3(sx * 0.806, fy, fz), Vector3(0.038, 0.013, 0.022), M, Vector3.ZERO, 10)
			_blob(parent, Vector3(sx * 0.836, fy, fz - 0.022), Vector3(0.022, 0.0125, 0.024), M, Vector3.ZERO, 10)
		_blob(parent, Vector3(sx * 0.796, y0 + 0.032, z0 + 0.030), Vector3(0.030, 0.016, 0.022), M2, Vector3(0.0, 0.0, 28.0 * sx), 10)
	else:
		# 放松手：四指并拢略弯 + 拇指
		for k in 4:
			var fy2: float = y0 + 0.036 - 0.024 * float(k)
			var f1 := Vector3(sx * 0.850, fy2, z0 + 0.004)
			var f2 := Vector3(sx * 0.892, fy2 - 0.004, z0 + 0.012 - 0.004 * float(k))
			var f3 := Vector3(sx * 0.922, fy2 - 0.012, z0 + 0.010 - 0.006 * float(k))
			_add(parent, _tube_mesh([f1, f2, f3], [0.0135, 0.0125, 0.0075], [0.014, 0.013, 0.008], Vector3.UP, 8, true, false), M)
		_add(parent, _tube_mesh([Vector3(sx * 0.800, y0 + 0.010, z0 + 0.036), Vector3(sx * 0.830, y0 + 0.002, z0 + 0.056), Vector3(sx * 0.858, y0 - 0.004, z0 + 0.058)], [0.016, 0.014, 0.009], [0.016, 0.014, 0.009], Vector3.UP, 8, true, false), M2)


# ================================================================ 头部 / 脸 / 头发

var _head_rings: Array = [
	# [y, cz, rx, rz]
	[1.598, 0.082, 0.015, 0.019],
	[1.606, 0.068, 0.034, 0.042],
	[1.622, 0.050, 0.055, 0.066],
	[1.645, 0.032, 0.074, 0.084],
	[1.670, 0.018, 0.088, 0.098],
	[1.696, 0.010, 0.095, 0.107],
	[1.722, 0.006, 0.100, 0.113],
	[1.752, 0.002, 0.102, 0.116],
	[1.788, -0.002, 0.098, 0.112],
	[1.824, -0.008, 0.087, 0.099],
	[1.854, -0.014, 0.065, 0.075],
	[1.872, -0.018, 0.034, 0.039],
	[1.878, -0.020, 0.008, 0.010],
]


func _face_ring(y: float) -> Array:
	var n: int = _head_rings.size()
	if y <= float(_head_rings[0][0]):
		return _head_rings[0]
	if y >= float(_head_rings[n - 1][0]):
		return _head_rings[n - 1]
	for i in n - 1:
		var r0: Array = _head_rings[i]
		var r1: Array = _head_rings[i + 1]
		if y >= float(r0[0]) and y <= float(r1[0]):
			var t: float = (y - float(r0[0])) / (float(r1[0]) - float(r0[0]))
			return [y, lerpf(float(r0[1]), float(r1[1]), t), lerpf(float(r0[2]), float(r1[2]), t), lerpf(float(r0[3]), float(r1[3]), t)]
	return _head_rings[n - 1]


## 脸部前表面 z（用于贴眼/眉/鼻）
func _face_z(x: float, y: float) -> float:
	var r: Array = _face_ring(y)
	var rx: float = maxf(float(r[2]), 0.001)
	var rz: float = float(r[3])
	var q: float = clampf(x / rx, -0.995, 0.995)
	return float(r[1]) + rz * sqrt(1.0 - q * q)


func _face_pt(x: float, y: float, off: float = 0.0) -> Vector3:
	return Vector3(x, y, _face_z(x, y) + off)


func _build_head() -> void:
	var head := _rest("Head", "HeadGear", "HeadModel")
	if head == null:
		return
	# ---------- 脖子（围巾内部，留一点皮肤与阴影）----------
	_add(head, _tube_mesh([Vector3(0.0, 1.49, -0.015), Vector3(0.0, 1.56, 0.0), Vector3(0.0, 1.63, 0.02)], [0.054, 0.052, 0.055], [0.056, 0.054, 0.056], Vector3.RIGHT, 16, true, false), _skin_mat())
	# ---------- 头部主体（平滑放样：下颌收尖、颧骨微弧、额头饱满）----------
	var hpath: Array = []
	var hra: Array = []
	var hrb: Array = []
	for r in _head_rings:
		hpath.append(Vector3(0.0, float(r[0]), float(r[1])))
		hra.append(float(r[2]))
		hrb.append(float(r[3]))
	_add(head, _tube_mesh(hpath, hra, hrb, Vector3.RIGHT, 30, true, false), _skin_mat(), "HeadMesh")
	# ---------- 耳朵（内收，大部分会被鬓角发束遮住）----------
	for sx in [-1.0, 1.0]:
		_blob(head, Vector3(sx * 0.102, 1.702, 0.000), Vector3(0.014, 0.029, 0.020), _skin_mat(), Vector3(0.0, sx * -10.0, sx * 6.0), 12)
		_blob(head, Vector3(sx * 0.109, 1.700, 0.003), Vector3(0.006, 0.017, 0.010), _m(C_SKIN_DK, 0.5, 0.72, 1.7, 0.0, Color(0.76, 0.55, 0.48)), Vector3.ZERO, 10)
	# ---------- 鼻子（小巧挺直的山根 → 鼻尖，微微隆起，不夸张）----------
	var npath: Array = [
		Vector3(0.0, 1.724, _face_z(0.0, 1.724) - 0.0015),
		Vector3(0.0, 1.708, _face_z(0.0, 1.708) + 0.0005),
		Vector3(0.0, 1.694, _face_z(0.0, 1.694) + 0.0035),
		Vector3(0.0, 1.683, _face_z(0.0, 1.683) + 0.0075),
		Vector3(0.0, 1.676, _face_z(0.0, 1.676) + 0.0058),
		Vector3(0.0, 1.672, _face_z(0.0, 1.672) + 0.0005),
	]
	var nra: Array = [0.0060, 0.0065, 0.0078, 0.0092, 0.0086, 0.0046]
	var nrb: Array = [0.0028, 0.0040, 0.0058, 0.0082, 0.0060, 0.0024]
	_add(head, _tube_mesh(npath, nra, nrb, Vector3.RIGHT, 12, true, false), _m(C_SKIN, 0.26, 0.72, 1.1, 0.0, Color(0.76, 0.55, 0.48)))
	# ---------- 眼睛 / 眉毛 / 眼睑 ----------
	_build_eyes(head)
	# ---------- 头发（多层分束，全部挂在 Head）----------
	_build_hair(head)


func _build_eyes(head: Node3D) -> void:
	var white := _flat_mat(Color(0.93, 0.92, 0.885))
	var white_sh := _flat_mat(Color(0.69, 0.72, 0.79))
	var lash_col := _flat_mat(Color(0.10, 0.07, 0.065))
	var lid_col := _flat_mat(Color(0.62, 0.42, 0.35))
	var brow_col := _flat_mat(Color(0.48, 0.32, 0.125))
	var iris_dk := _flat_mat(Color(0.14, 0.085, 0.055))
	var iris_mid := _flat_mat(Color(0.56, 0.325, 0.085))
	var iris_hi := _flat_mat(Color(0.86, 0.585, 0.19))
	var pupil_col := _flat_mat(Color(0.035, 0.03, 0.035))
	var glint := _flat_mat(Color(0.99, 0.98, 0.93))
	for sx in [-1.0, 1.0]:
		# 眼中心：x=±0.047（u>0 为外眼角方向），眼型细长上挑、带少年锐气
		var ex: float = sx * 0.047
		var ey: float = 1.7135
		var hw: float = 0.0305
		var tilt: float = 0.0048
		# --- 眼白：上下眼睑之间的弯月面（贴脸网格）---
		var u_steps: int = 12
		var v_steps: int = 3
		var vv := PackedVector3Array()
		var vi := PackedInt32Array()
		for iu in u_steps + 1:
			var u: float = -1.0 + 2.0 * float(iu) / float(u_steps)
			var y_top: float = _eye_top(ey, tilt, u)
			var y_bot: float = _eye_bot(ey, tilt, u)
			for iv in v_steps + 1:
				var vt: float = float(iv) / float(v_steps)
				var yy: float = lerpf(y_bot, y_top, vt)
				var xx: float = ex + sx * u * hw * (1.0 - 0.10 * absf(u) * absf(u))
				vv.append(_face_pt(xx, yy, 0.0022 + 0.0006 * vt))
		for iu in u_steps:
			for iv in v_steps:
				var a: int = iu * (v_steps + 1) + iv
				var b: int = a + 1
				var c: int = (iu + 1) * (v_steps + 1) + iv
				var d: int = c + 1
				if sx > 0.0:
					vi.append_array([a, c, b, b, c, d])
				else:
					vi.append_array([a, b, c, b, d, c])
		_add(head, _make_mesh(vv, vi), white)
		# 眼白上部阴影带（紧贴上眼睑，增加眼神深度）
		var sv := PackedVector3Array()
		var si := PackedInt32Array()
		for iu in u_steps + 1:
			var u2: float = -1.0 + 2.0 * float(iu) / float(u_steps)
			var y_top2: float = _eye_top(ey, tilt, u2)
			var y_low2: float = y_top2 - 0.0038 * pow(maxf(1.0 - u2 * u2, 0.0), 0.4)
			var xx2: float = ex + sx * u2 * hw * (1.0 - 0.10 * absf(u2) * absf(u2))
			sv.append(_face_pt(xx2, y_low2, 0.0030))
			sv.append(_face_pt(xx2, y_top2, 0.0030))
		for iu in u_steps:
			var a2: int = iu * 2
			var b2: int = a2 + 1
			var c2: int = a2 + 2
			var d2: int = a2 + 3
			if sx > 0.0:
				si.append_array([a2, c2, b2, b2, c2, d2])
			else:
				si.append_array([a2, b2, c2, b2, d2, c2])
		_add(head, _make_mesh(sv, si), white_sh)
		# --- 虹膜（深边 → 琥珀 → 下亮圈 → 瞳孔 → 高光）---
		var icx: float = ex - sx * 0.0010
		var icy: float = ey + 0.0020
		_add(head, _iris_disc(icx, icy, 0.0106, 0.0118, 0.0036), iris_dk)
		_add(head, _iris_disc(icx, icy, 0.0091, 0.0102, 0.0041), iris_mid)
		_add(head, _iris_disc(icx, icy - 0.0024, 0.0066, 0.0065, 0.0045), iris_hi)
		_add(head, _iris_disc(icx, icy + 0.0010, 0.0046, 0.0060, 0.0049), pupil_col)
		_add(head, _iris_disc(icx - 0.0034, icy + 0.0038, 0.0023, 0.0025, 0.0054), glint)
		_add(head, _iris_disc(icx + 0.0034, icy - 0.0046, 0.0013, 0.0014, 0.0052), glint)
		# --- 上眼睑粗睫毛线（外眼角拉长上挑）---
		var uv := PackedVector3Array()
		var ui2 := PackedInt32Array()
		var ul_steps: int = 16
		for iu in ul_steps + 1:
			var u3: float = -1.04 + 2.16 * float(iu) / float(ul_steps)
			var uc: float = clampf(u3, -1.0, 1.0)
			var y_top3: float = _eye_top(ey, tilt, uc)
			var wing: float = smoothstep(0.80, 1.12, u3)
			var y_base: float = y_top3 + wing * (0.0038 + 0.0048 * (u3 - 0.80) / 0.32)
			var th_upper: float = 0.0044 * (1.0 - 0.35 * wing) + 0.0012 * pow(maxf(-u3, 0.0), 2.0)
			var y_in: float = y_base - 0.0008
			var y_out: float = y_base + th_upper
			var xx3: float = ex + sx * (u3 + 0.04 * wing) * hw * (1.0 - 0.10 * uc * uc)
			uv.append(_face_pt(xx3, y_in, 0.0062))
			uv.append(_face_pt(xx3, y_out, 0.0062))
		for iu in ul_steps:
			var a3: int = iu * 2
			var b3: int = a3 + 1
			var c3: int = a3 + 2
			var d3: int = a3 + 3
			if sx > 0.0:
				ui2.append_array([a3, c3, b3, b3, c3, d3])
			else:
				ui2.append_array([a3, b3, c3, b3, d3, c3])
		_add(head, _make_mesh(uv, ui2), lash_col)
		# 外眼角两根短睫毛
		for li in 2:
			var sbx: float = ex + sx * hw * (0.94 + 0.07 * float(li))
			var sby: float = ey + tilt + 0.0112 + 0.0030 * float(li)
			var p0: Vector3 = _face_pt(sbx, sby, 0.0068)
			var p1: Vector3 = _face_pt(sbx + sx * (0.007 + 0.004 * float(li)), sby + 0.005 + 0.002 * float(li), 0.0068)
			var lv := PackedVector3Array([p0 + Vector3(0, -0.0007, 0), p1 + Vector3(0, -0.0002, 0), p1 + Vector3(0, 0.0004, 0), p0 + Vector3(0, 0.0007, 0)])
			var li2 := PackedInt32Array([0, 1, 2, 0, 2, 3] if sx > 0.0 else [0, 2, 1, 0, 3, 2])
			_add(head, _make_mesh(lv, li2), lash_col)
		# --- 下眼睑细线（外侧半段）---
		var lv2 := PackedVector3Array()
		var li3 := PackedInt32Array()
		var ll_steps: int = 9
		for iu in ll_steps + 1:
			var u4: float = lerpf(-0.28, 1.02, float(iu) / float(ll_steps))
			var uc2: float = clampf(u4, -1.0, 1.0)
			var y_b: float = _eye_bot(ey, tilt, uc2)
			var xx4: float = ex + sx * u4 * hw * (1.0 - 0.10 * uc2 * uc2)
			lv2.append(_face_pt(xx4, y_b - 0.0005, 0.0046))
			lv2.append(_face_pt(xx4, y_b + 0.0017, 0.0046))
		for iu in ll_steps:
			var a4: int = iu * 2
			var b4: int = a4 + 1
			var c4: int = a4 + 2
			var d4: int = a4 + 3
			if sx > 0.0:
				li3.append_array([a4, c4, b4, b4, c4, d4])
			else:
				li3.append_array([a4, b4, c4, b4, d4, c4])
		_add(head, _make_mesh(lv2, li3), lid_col)
		# --- 双眼皮褶线 ---
		var dv := PackedVector3Array()
		var di := PackedInt32Array()
		var dl: int = 10
		for iu in dl + 1:
			var u5: float = lerpf(-0.75, 0.95, float(iu) / float(dl))
			var yt5: float = _eye_top(ey, tilt, u5)
			var yc5: float = yt5 + 0.0078 + 0.0012 * (1.0 - u5 * u5)
			var xx5: float = ex + sx * u5 * hw
			dv.append(_face_pt(xx5, yc5 - 0.0006, 0.0032))
			dv.append(_face_pt(xx5, yc5 + 0.0006, 0.0032))
		for iu in dl:
			var a5: int = iu * 2
			var b5: int = a5 + 1
			var c5: int = a5 + 2
			var d5: int = a5 + 3
			if sx > 0.0:
				di.append_array([a5, c5, b5, b5, c5, d5])
			else:
				di.append_array([a5, b5, c5, b5, d5, c5])
		_add(head, _make_mesh(dv, di), _flat_mat(Color(0.70, 0.49, 0.40)))
		# --- 眉毛（剑眉：压得较低、内粗外细、微微上挑）---
		var brv := PackedVector3Array()
		var bri := PackedInt32Array()
		var bl: int = 12
		for iu in bl + 1:
			var tb: float = float(iu) / float(bl)
			var bx: float = ex + sx * lerpf(-0.031, 0.041, tb)
			var byc: float = ey + 0.0245 + 0.0098 * sin(tb * PI * 0.52) - 0.0012 * tb
			var bhw: float = lerpf(0.0044, 0.0019, pow(tb, 1.25)) * (0.78 + 0.32 * sin(tb * PI))
			brv.append(_face_pt(bx, byc + bhw, 0.0036))
			brv.append(_face_pt(bx, byc - bhw, 0.0036))
		for iu in bl:
			var a6: int = iu * 2
			var b6: int = a6 + 1
			var c6: int = a6 + 2
			var d6: int = a6 + 3
			if sx > 0.0:
				bri.append_array([a6, c6, b6, b6, c6, d6])
			else:
				bri.append_array([a6, b6, c6, b6, d6, c6])
		_add(head, _make_mesh(brv, bri), brow_col)


func _eye_top(ey: float, tilt: float, u: float) -> float:
	return ey + tilt * u + 0.0128 * pow(maxf(1.0 - u * u, 0.0), 0.55) - 0.0032 * pow(maxf(u, 0.0), 3.0) + 0.0015 * pow(maxf(-u, 0.0), 3.0)


func _eye_bot(ey: float, tilt: float, u: float) -> float:
	return ey + tilt * u * 0.5 - 0.0082 * pow(maxf(1.0 - u * u, 0.0), 0.8)


## 贴脸椭圆盘（虹膜层）：在脸表面以 face_z 投影，保证贴合
func _iris_disc(cx: float, cy: float, rx: float, ry: float, zoff: float, segs: int = 24) -> ArrayMesh:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.append(_face_pt(cx, cy, zoff))
	for i in segs:
		var a: float = TAU * float(i) / float(segs)
		verts.append(_face_pt(cx + cos(a) * rx, cy + sin(a) * ry, zoff))
	for i in segs:
		idx.append_array([0, 1 + i, 1 + (i + 1) % segs])
	return _make_mesh(verts, idx)


func _build_hair(head: Node3D) -> void:
	var hair := _m(C_HAIR, 0.60, 0.64, 1.45, 0.0, Color(0.52, 0.50, 0.74))
	var hi := _m(C_HAIR_HI, 0.58, 0.70, 1.45, 0.0, Color(0.52, 0.50, 0.74))
	var lo := _m(C_HAIR_LO, 0.62, 0.62, 1.5, 0.0, Color(0.52, 0.50, 0.74))
	var dk := _m(C_HAIR_DK, 0.64, 0.60, 1.5, 0.0, Color(0.52, 0.50, 0.74))
	var ref_c := Vector3(0.0, 1.760, -0.010)
	# ---------- 发底（贴合头骨，全部用发色，缝隙里不会露出"秃顶"）----------
	_blob(head, Vector3(0.0, 1.768, -0.026), Vector3(0.113, 0.106, 0.124), lo, Vector3.ZERO, 20)
	_blob(head, Vector3(0.0, 1.830, 0.016), Vector3(0.101, 0.052, 0.092), hair, Vector3.ZERO, 18)
	_blob(head, Vector3(0.0, 1.708, -0.068), Vector3(0.096, 0.086, 0.078), lo, Vector3.ZERO, 16)
	# ---------- 后脑 / 后颈发束（6 束，从头顶旋涡向后下散开，发尾微微外翘）----------
	var back_x: Array = [-0.086, -0.052, -0.018, 0.018, 0.052, 0.086]
	for i in back_x.size():
		var bx: float = back_x[i]
		var sgn: float = 1.0 if bx >= 0.0 else -1.0
		var ax: float = absf(bx)
		var pts: Array = [
			Vector3(bx * 0.40, 1.892 - 0.020 * ax, -0.026),
			Vector3(bx * 0.78, 1.876, -0.074),
			Vector3(bx * 1.00, 1.822, -0.108 + 0.02 * ax),
			Vector3(bx * 1.06, 1.752, -0.118 + 0.03 * ax),
			Vector3(bx * 1.08 + sgn * 0.010, 1.690 + 0.016 * float(i % 2), -0.102 + 0.03 * ax),
			Vector3(bx * 1.10 + sgn * 0.022, 1.652 + 0.022 * float(i % 2), -0.072 + 0.04 * ax),
		]
		var w: float = 0.060 if ax < 0.06 else 0.054
		_add(head, _lock_mesh(pts, [w * 0.70, w, w * 0.96, w * 0.82, w * 0.54, 0.006], 0.34, ref_c), dk if i % 3 == 0 else (lo if i % 3 == 1 else hair))
	# 后颈发尾（四束，盖住发底边缘，垂到围巾/立领上方）
	for ni in 4:
		var nx: float = [-0.066, -0.024, 0.024, 0.066][ni]
		_add(head, _lock_mesh([
			Vector3(nx * 0.80, 1.722, -0.086), Vector3(nx * 0.96, 1.684, -0.080),
			Vector3(nx * 1.04, 1.640, -0.060), Vector3(nx * 1.10 + (0.006 if nx > 0.0 else -0.006), 1.604, -0.040),
		], [0.034, 0.040, 0.030, 0.005], 0.32, ref_c), lo if ni % 2 == 0 else dk)
	# ---------- 两侧发束（每侧 4 束，贴头修脸型）----------
	for sx in [-1.0, 1.0]:
		# 鬓角（太阳穴 → 颧骨下方，细长，尖端收细）
		_add(head, _lock_mesh([
			Vector3(sx * 0.084, 1.838, 0.052), Vector3(sx * 0.100, 1.792, 0.068),
			Vector3(sx * 0.103, 1.740, 0.068), Vector3(sx * 0.096, 1.694, 0.058),
			Vector3(sx * 0.086, 1.656, 0.044),
		], [0.030, 0.036, 0.030, 0.020, 0.004], 0.42, Vector3(sx * 0.010, 1.735, 0.0)), hair if sx > 0.0 else lo)
		# 耳前侧发束（掠过耳前，向后微翘）
		_add(head, _lock_mesh([
			Vector3(sx * 0.090, 1.846, 0.022), Vector3(sx * 0.112, 1.804, 0.024),
			Vector3(sx * 0.118, 1.752, 0.014), Vector3(sx * 0.112, 1.706, 0.002),
			Vector3(sx * 0.102, 1.676, -0.010),
		], [0.032, 0.040, 0.034, 0.022, 0.004], 0.40, ref_c), hi if sx > 0.0 else hair)
		# 耳上侧发束（盖住耳上，从头顶侧面滑下）
		_add(head, _lock_mesh([
			Vector3(sx * 0.076, 1.858, -0.024), Vector3(sx * 0.108, 1.812, -0.036),
			Vector3(sx * 0.116, 1.752, -0.046), Vector3(sx * 0.112, 1.696, -0.048),
			Vector3(sx * 0.108, 1.654, -0.036),
		], [0.040, 0.048, 0.042, 0.028, 0.005], 0.38, ref_c), lo if sx > 0.0 else hair)
		# 耳后侧发束（后侧衔接后脑）
		_add(head, _lock_mesh([
			Vector3(sx * 0.058, 1.852, -0.066), Vector3(sx * 0.094, 1.800, -0.080),
			Vector3(sx * 0.106, 1.742, -0.086), Vector3(sx * 0.110, 1.688, -0.074),
			Vector3(sx * 0.118, 1.652, -0.052),
		], [0.044, 0.050, 0.046, 0.030, 0.005], 0.36, ref_c), hair)
		# 耳后外翘的小发尾（剪影破口）
		_add(head, _lock_mesh([
			Vector3(sx * 0.092, 1.700, -0.064), Vector3(sx * 0.114, 1.670, -0.054),
			Vector3(sx * 0.136, 1.648, -0.034),
		], [0.026, 0.022, 0.004], 0.38, ref_c), hi)
	# ---------- 头顶大束（偏分，从分缝向两侧贴着头型铺开，最高点约 1.925）----------
	# 右侧（+X）3 大束 + 1 条顶层高光发束
	_add(head, _lock_mesh([
		Vector3(-0.024, 1.886, 0.028), Vector3(0.018, 1.906, 0.052), Vector3(0.062, 1.902, 0.060),
		Vector3(0.100, 1.870, 0.050), Vector3(0.121, 1.818, 0.030), Vector3(0.127, 1.766, 0.008),
	], [0.032, 0.050, 0.050, 0.042, 0.028, 0.005], 0.27, ref_c), hair)
	_add(head, _lock_mesh([
		Vector3(-0.024, 1.890, -0.006), Vector3(0.020, 1.908, 0.014), Vector3(0.066, 1.900, 0.014),
		Vector3(0.102, 1.862, -0.002), Vector3(0.120, 1.808, -0.028), Vector3(0.120, 1.752, -0.048),
	], [0.032, 0.050, 0.050, 0.042, 0.028, 0.005], 0.27, ref_c), hi)
	_add(head, _lock_mesh([
		Vector3(-0.020, 1.878, -0.042), Vector3(0.022, 1.892, -0.040), Vector3(0.064, 1.876, -0.052),
		Vector3(0.096, 1.838, -0.070), Vector3(0.110, 1.782, -0.088), Vector3(0.108, 1.726, -0.080),
	], [0.032, 0.048, 0.048, 0.040, 0.026, 0.005], 0.28, ref_c), lo)
	_add(head, _lock_mesh([
		Vector3(-0.016, 1.900, 0.008), Vector3(0.016, 1.916, 0.034), Vector3(0.056, 1.912, 0.048),
		Vector3(0.088, 1.886, 0.042), Vector3(0.106, 1.848, 0.026),
	], [0.022, 0.036, 0.036, 0.028, 0.004], 0.30, ref_c), hi)
	# 左侧（-X）3 大束 + 1 条顶层高光发束
	_add(head, _lock_mesh([
		Vector3(-0.026, 1.886, 0.026), Vector3(-0.064, 1.902, 0.050), Vector3(-0.098, 1.890, 0.056),
		Vector3(-0.121, 1.850, 0.044), Vector3(-0.130, 1.800, 0.024), Vector3(-0.126, 1.758, 0.006),
	], [0.032, 0.048, 0.048, 0.040, 0.028, 0.005], 0.27, ref_c), lo)
	_add(head, _lock_mesh([
		Vector3(-0.026, 1.890, -0.008), Vector3(-0.070, 1.902, 0.006), Vector3(-0.106, 1.882, -0.006),
		Vector3(-0.130, 1.840, -0.026), Vector3(-0.134, 1.782, -0.048), Vector3(-0.126, 1.736, -0.052),
	], [0.032, 0.050, 0.048, 0.040, 0.028, 0.005], 0.27, ref_c), hair)
	_add(head, _lock_mesh([
		Vector3(-0.022, 1.876, -0.044), Vector3(-0.066, 1.888, -0.050), Vector3(-0.102, 1.862, -0.068),
		Vector3(-0.124, 1.818, -0.086), Vector3(-0.124, 1.762, -0.090), Vector3(-0.118, 1.722, -0.076),
	], [0.032, 0.048, 0.046, 0.038, 0.026, 0.005], 0.28, ref_c), hi)
	_add(head, _lock_mesh([
		Vector3(-0.022, 1.900, -0.010), Vector3(-0.056, 1.916, 0.002), Vector3(-0.092, 1.902, -0.006),
		Vector3(-0.114, 1.870, -0.026), Vector3(-0.122, 1.838, -0.040),
	], [0.022, 0.034, 0.032, 0.026, 0.004], 0.30, ref_c), hi)
	# 头顶翘起的小呆毛（两小束，破开顶部轮廓，增加少年气）
	_add(head, _lock_mesh([
		Vector3(-0.012, 1.908, 0.002), Vector3(0.000, 1.924, 0.022), Vector3(0.020, 1.930, 0.044),
		Vector3(0.042, 1.920, 0.060),
	], [0.016, 0.022, 0.018, 0.003], 0.30, ref_c), hi)
	_add(head, _lock_mesh([
		Vector3(0.036, 1.894, -0.026), Vector3(0.056, 1.920, -0.018), Vector3(0.078, 1.922, 0.000),
	], [0.016, 0.022, 0.003], 0.36, ref_c), hair)
	# ---------- 刘海 / 前额发束（偏分：右侧斜扫、左侧分缕，发尖停在眉眼上方，不遮眼）----------
	# 主刘海（从分缝扫向右侧眉上，尖端停在右眉外上方）
	_add(head, _lock_mesh([
		Vector3(-0.026, 1.874, 0.068), Vector3(0.002, 1.848, 0.102), Vector3(0.028, 1.808, 0.124),
		Vector3(0.050, 1.770, 0.129), Vector3(0.068, 1.740, 0.120),
	], [0.026, 0.036, 0.034, 0.024, 0.003], 0.32, ref_c), hi)
	# 右侧副刘海（斜盖右额角 → 太阳穴）
	_add(head, _lock_mesh([
		Vector3(0.026, 1.856, 0.074), Vector3(0.058, 1.828, 0.100), Vector3(0.084, 1.788, 0.108),
		Vector3(0.103, 1.744, 0.100), Vector3(0.113, 1.700, 0.084),
	], [0.028, 0.038, 0.036, 0.026, 0.003], 0.32, ref_c), hair)
	# 左侧主斜刘海（从分缝往左扫过左眉上方，偏长）
	_add(head, _lock_mesh([
		Vector3(-0.030, 1.872, 0.068), Vector3(-0.048, 1.846, 0.100), Vector3(-0.064, 1.806, 0.120),
		Vector3(-0.075, 1.764, 0.125), Vector3(-0.080, 1.734, 0.116),
	], [0.026, 0.035, 0.033, 0.023, 0.003], 0.32, ref_c), hair)
	# 左额角外扫发束
	_add(head, _lock_mesh([
		Vector3(-0.050, 1.856, 0.070), Vector3(-0.078, 1.824, 0.096), Vector3(-0.098, 1.784, 0.102),
		Vector3(-0.110, 1.738, 0.094), Vector3(-0.113, 1.694, 0.080),
	], [0.028, 0.038, 0.036, 0.026, 0.003], 0.32, ref_c), lo)
	# 额前中央/右中三束主碎刘海（压住大额头，尖端停在两眉之间/眉上）
	_add(head, _lock_mesh([
		Vector3(-0.014, 1.862, 0.084), Vector3(-0.002, 1.828, 0.110), Vector3(0.008, 1.790, 0.126),
		Vector3(0.014, 1.752, 0.128), Vector3(0.010, 1.726, 0.118),
	], [0.024, 0.034, 0.032, 0.022, 0.003], 0.34, ref_c), hi)
	_add(head, _lock_mesh([
		Vector3(-0.034, 1.860, 0.082), Vector3(-0.044, 1.826, 0.108), Vector3(-0.052, 1.790, 0.124),
		Vector3(-0.058, 1.756, 0.124), Vector3(-0.064, 1.730, 0.114),
	], [0.022, 0.030, 0.028, 0.020, 0.003], 0.34, ref_c), hair)
	_add(head, _lock_mesh([
		Vector3(0.018, 1.860, 0.082), Vector3(0.034, 1.822, 0.108), Vector3(0.048, 1.786, 0.122),
		Vector3(0.058, 1.752, 0.122), Vector3(0.066, 1.730, 0.114),
	], [0.022, 0.030, 0.028, 0.020, 0.003], 0.34, ref_c), lo)
	# 额前细碎刘海（4 束，错落填补发束间隙，增加空气感）
	_add(head, _lock_mesh([
		Vector3(-0.012, 1.860, 0.088), Vector3(0.000, 1.828, 0.112), Vector3(0.010, 1.792, 0.126),
		Vector3(0.018, 1.756, 0.124),
	], [0.022, 0.030, 0.026, 0.004], 0.34, ref_c), hi)
	_add(head, _lock_mesh([
		Vector3(0.040, 1.844, 0.088), Vector3(0.052, 1.808, 0.112), Vector3(0.062, 1.774, 0.122),
		Vector3(0.072, 1.744, 0.116),
	], [0.022, 0.028, 0.024, 0.004], 0.34, ref_c), lo)
	_add(head, _lock_mesh([
		Vector3(-0.052, 1.840, 0.084), Vector3(-0.062, 1.806, 0.108), Vector3(-0.070, 1.774, 0.118),
		Vector3(-0.074, 1.750, 0.112),
	], [0.022, 0.028, 0.024, 0.004], 0.34, ref_c), hi)
	_add(head, _lock_mesh([
		Vector3(-0.096, 1.792, 0.066), Vector3(-0.108, 1.748, 0.084), Vector3(-0.110, 1.706, 0.084),
		Vector3(-0.102, 1.670, 0.072),
	], [0.022, 0.030, 0.024, 0.004], 0.38, ref_c), hair)
	# 右侧长鬓角发束（垂到下颌角，修饰脸型）
	_add(head, _lock_mesh([
		Vector3(0.110, 1.760, 0.036), Vector3(0.120, 1.718, 0.042), Vector3(0.118, 1.680, 0.036),
		Vector3(0.108, 1.650, 0.026),
	], [0.024, 0.030, 0.024, 0.004], 0.40, Vector3(0.045, 1.735, 0.02)), hair)
	_add(head, _lock_mesh([
		Vector3(-0.112, 1.752, 0.034), Vector3(-0.122, 1.712, 0.040), Vector3(-0.118, 1.676, 0.034),
		Vector3(-0.108, 1.650, 0.024),
	], [0.024, 0.028, 0.022, 0.004], 0.40, Vector3(-0.045, 1.735, 0.02)), lo)


# ================================================================ 围巾（绕颈三圈 + 胸前垂结 + 背后动态长飘带）

func _build_scarf() -> void:
	var chest := _rest("spine_03", "ScarfChest", "ScarfChestModel")
	if chest == null:
		return
	var mat_m := _m(C_CRIMSON, 0.78, 0.66, 1.9, 0.0, Color(0.62, 0.56, 0.78))
	var mat_h := _m(C_CRIMSON_HI, 0.76, 0.68, 1.9, 0.0, Color(0.62, 0.56, 0.78))
	var mat_d := _m(C_CRIMSON_DK, 0.80, 0.62, 1.9, 0.0, Color(0.62, 0.56, 0.78))
	# 脖子上的三层堆叠布卷（覆盖下巴到嘴，上缘停在下鼻梁/鼻翼下方）
	_add(chest, _coil_mesh(Vector3(0.0, 1.550, 0.006), 0.136, 0.112, 0.054, 0.044, 5, 0.24, 0.4, 52, 12, 0.10, 0.016, 0.014), mat_d)
	_add(chest, _coil_mesh(Vector3(0.0, 1.596, 0.012), 0.124, 0.102, 0.050, 0.040, 6, 0.23, 2.1, 52, 12, -0.06, 0.014, -0.016), mat_m)
	_add(chest, _coil_mesh(Vector3(0.0, 1.636, 0.015), 0.110, 0.093, 0.042, 0.034, 5, 0.21, 1.2, 52, 12, 0.05, 0.012, 0.008), mat_h)
	# 左肩前方斜搭的一圈（从右肩绕到左胸，做出围巾层层裹住的感觉）
	_add(chest, _coil_mesh(Vector3(0.0, 1.522, 0.002), 0.166, 0.122, 0.048, 0.036, 4, 0.18, 3.0, 52, 12, 0.20, 0.012, 0.022), mat_m)
	# 斜向叠压的围巾折片（从右肩斜压到左胸/从左上压到右下，打破三层圆环的呆板感）
	_add(chest, _lock_mesh([
		Vector3(-0.118, 1.612, 0.072), Vector3(-0.060, 1.598, 0.118), Vector3(0.010, 1.575, 0.136),
		Vector3(0.072, 1.548, 0.118), Vector3(0.122, 1.522, 0.078),
	], [0.042, 0.062, 0.070, 0.058, 0.032], 0.22, Vector3(0.0, 1.47, 0.0)), mat_h)
	_add(chest, _lock_mesh([
		Vector3(-0.104, 1.634, 0.068), Vector3(-0.050, 1.648, 0.104), Vector3(0.008, 1.646, 0.122),
		Vector3(0.062, 1.630, 0.112), Vector3(0.104, 1.604, 0.078),
	], [0.034, 0.046, 0.050, 0.042, 0.026], 0.22, Vector3(0.0, 1.50, 0.0)), mat_m)
	_add(chest, _lock_mesh([
		Vector3(-0.086, 1.534, 0.082), Vector3(-0.030, 1.522, 0.124), Vector3(0.036, 1.512, 0.126),
		Vector3(0.090, 1.506, 0.092),
	], [0.034, 0.050, 0.050, 0.028], 0.22, Vector3(0.0, 1.42, 0.0)), mat_d)
	# 正面左侧打结（布团 + 两片翻折布角）
	_blob(chest, Vector3(-0.074, 1.570, 0.118), Vector3(0.048, 0.046, 0.038), mat_h, Vector3(0.0, 0.0, 20.0), 14)
	_blob(chest, Vector3(-0.086, 1.548, 0.122), Vector3(0.036, 0.034, 0.032), mat_d, Vector3.ZERO, 12)
	# 垂在胸前的围巾折角（带破边的长垂布，边缘金红滚边）
	var drape_pts: Array = [
		Vector3(-0.070, 1.552, 0.128), Vector3(-0.086, 1.492, 0.150), Vector3(-0.094, 1.414, 0.157),
		Vector3(-0.088, 1.336, 0.151), Vector3(-0.072, 1.270, 0.140), Vector3(-0.060, 1.232, 0.131),
	]
	_add(chest, _lock_mesh(drape_pts, [0.048, 0.072, 0.076, 0.070, 0.050, 0.010], 0.20, null, Vector3(-0.10, 0.12, 1.0)), mat_m)
	_add(chest, _lock_mesh([Vector3(-0.082, 1.300, 0.150), Vector3(-0.092, 1.244, 0.142), Vector3(-0.100, 1.192, 0.132)], [0.034, 0.024, 0.005], 0.26, null, Vector3(-0.10, 0.12, 1.0)), mat_d)
	_add(chest, _lock_mesh([Vector3(-0.064, 1.292, 0.146), Vector3(-0.056, 1.236, 0.138), Vector3(-0.050, 1.186, 0.128)], [0.030, 0.022, 0.005], 0.26, null, Vector3(-0.10, 0.12, 1.0)), mat_h)
	var drape2: Array = [
		Vector3(-0.050, 1.548, 0.132), Vector3(-0.040, 1.492, 0.154), Vector3(-0.030, 1.424, 0.162),
		Vector3(-0.034, 1.360, 0.156), Vector3(-0.046, 1.312, 0.146),
	]
	_add(chest, _lock_mesh(drape2, [0.040, 0.058, 0.060, 0.048, 0.010], 0.28, null, Vector3(0.10, 0.12, 1.0)), mat_h)
	# 垂布边上的破旧流苏（几根细布条）
	for k in 4:
		var fx: float = -0.088 + 0.014 * float(k)
		var f0 := Vector3(fx, 1.246, 0.142)
		var f1 := Vector3(fx - 0.010 + 0.006 * float(k), 1.196 - 0.012 * float(k % 2), 0.134)
		_add(chest, _lock_mesh([f0, f1], [0.015, 0.004], 0.40, null, Vector3(0.0, 0.1, 1.0)), mat_d if k % 2 == 0 else mat_m)
	# 右侧肩头垂下的短尾
	_add(chest, _lock_mesh([Vector3(0.118, 1.542, 0.070), Vector3(0.150, 1.480, 0.088), Vector3(0.158, 1.408, 0.090), Vector3(0.146, 1.350, 0.082)], [0.050, 0.064, 0.056, 0.010], 0.28, null, Vector3(0.5, 0.1, 0.9)), mat_d)
	# ---------- 身后长飘带（动态，测试要求：ScarfTail 挂在 ScarfChest 下）----------
	var tail_anchor := Node3D.new()
	tail_anchor.name = "ScarfTail"
	tail_anchor.position = Vector3(0.032, 1.565, -0.105)
	chest.add_child(tail_anchor)
	host._scarf_node = tail_anchor
	host._scarf_mesh = ArrayMesh.new()
	host._scarf_segs = 12
	host._scarf_len = 1.28
	host._scarf_w0 = 0.24
	host._scarf_w1 = 0.115
	host._scarf_droop = 0.23
	var smi := MeshInstance3D.new()
	smi.name = "ScarfMesh"
	smi.mesh = host._scarf_mesh
	smi.material_override = mat_m
	tail_anchor.add_child(smi)
	host._rebuild_ribbon(host._scarf_mesh, host._scarf_segs, host._scarf_len, host._scarf_w0, host._scarf_w1, host._scarf_droop, 0.0)
	# 第二根较窄较短的暗色飘带（层次感）
	var tail2 := Node3D.new()
	tail2.name = "ScarfTail2"
	tail2.position = Vector3(-0.040, 1.555, -0.100)
	tail2.rotation_degrees = Vector3(0.0, 6.0, 0.0)
	chest.add_child(tail2)
	var m2 := ArrayMesh.new()
	# 用较短参数复用 ribbon：临时借用 _scarf_mesh? 直接生成一个小 ArrayMesh 并挂上
	var smi2 := MeshInstance3D.new()
	smi2.name = "ScarfMesh2"
	smi2.mesh = m2
	smi2.material_override = mat_d
	tail2.add_child(smi2)
	# 保存到 host 以在 _process 中随动（通过元数据挂在节点上）
	host.set_meta("scarf_tail2_mesh", m2)
	host.set_meta("scarf_tail2_node", tail2)
	_rebuild_secondary_tail(m2, 0.0)

## 第二根较窄的暗色飘带（挂在 ScarfTail2 局部，向后延伸 -Z）
func _rebuild_secondary_tail(mesh: ArrayMesh, t: float) -> void:
	if mesh == null:
		return
	var segs: int = 10
	var length: float = 0.84
	var w0: float = 0.165
	var w1: float = 0.075
	var droop: float = 0.165
	var cols: int = 5
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var idx := PackedInt32Array()
	var tip_off: Array = [0.05, 0.17, 0.02, 0.11, 0.04]
	for i in segs + 1:
		var f: float = float(i) / float(segs)
		var w: float = lerpf(w0, w1, f)
		for c in cols:
			var u: float = float(c) / float(cols - 1) * 2.0 - 1.0
			var ff: float = f + float(tip_off[c]) * pow(f, 6.5) / length
			var z: float = -length * (ff - 0.24 * ff * ff)
			var y: float = -droop * pow(f, 1.3) + sin(t * 4.1 - f * 4.4 + 1.4) * 0.05 * f
			y += absf(u) * 0.022 * sin(t * 3.1 - f * 5.0) * f
			var xc: float = sin(t * 2.7 - f * 2.8 + 1.0) * 0.06 * f
			var x: float = xc + u * w * 0.5
			var bulge: float = 0.024 * sin(f * 5.4 + t * 1.7 + 0.8) * f * (1.0 - u * u)
			verts.append(Vector3(x, y, z + bulge))
			normals.append(Vector3(u * 0.3, 0.78, -0.55).normalized())
	for i in segs:
		for c in cols - 1:
			var a: int = i * cols + c
			var b: int = a + 1
			var d: int = (i + 1) * cols + c
			var e: int = d + 1
			idx.append_array([a, d, b, b, d, e])
	if not mesh.get_surface_count() == 0:
		mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = idx
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
