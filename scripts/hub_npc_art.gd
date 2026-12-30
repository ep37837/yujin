class_name HubNpcArt
extends RefCounted
## 局外 6 个 NPC 的 3D 建模（程序化网格 + HubArt 的墨线材质）。
## 每个 NPC 正面朝 +Z（朝向南侧相机），脚底在 y=0；build() 返回的模型按 design_h 设定原始高度，
## hub_art.make_npc 再按 hub_data 的 sprite_h 统一缩放。

const DESIGN_H: Dictionary = {
	"blacksmith": 2.20, "merchant": 1.52, "ranger": 2.30,
	"artisan": 2.10, "witch": 2.42, "keeper": 2.16,
}


static func design_h(id: String) -> float:
	return float(DESIGN_H.get(id, 2.0))


static func build(a: HubArt, id: String) -> Node3D:
	match id:
		"blacksmith": return _blacksmith(a)
		"merchant": return _merchant(a)
		"ranger": return _ranger(a)
		"artisan": return _artisan(a)
		"witch": return _witch(a)
		"keeper": return _keeper(a)
	return _blacksmith(a)


# ================================================================ 共用小工具

static func _eyes(a: HubArt, g: Node3D, y: float, z: float, gap: float, r: float, iris: Color, glow: float = 0.0) -> void:
	for sx in [-1.0, 1.0]:
		# 眼白 + 瞳孔 + 高光
		a._ball(g, Vector3(sx * gap, y, z), Vector3(r * 1.35, r * 1.0, r * 0.55), Color(0.92, 0.90, 0.84), Vector3.ZERO, {"segs": 10})
		if glow > 0.0:
			a._ball_glow(g, Vector3(sx * gap, y, z + r * 0.45), Vector3(r * 0.78, r * 0.78, r * 0.4), iris, glow)
		else:
			a._ball(g, Vector3(sx * gap, y, z + r * 0.42), Vector3(r * 0.72, r * 0.72, r * 0.42), iris, Vector3.ZERO, {"segs": 8})
			a._ball(g, Vector3(sx * gap - r * 0.22, y + r * 0.24, z + r * 0.68), Vector3(r * 0.24, r * 0.24, r * 0.14), Color(1, 1, 1), Vector3.ZERO, {"segs": 6, "ink": 0.0, "glow": 0.8})
		# 上眼睑墨线
		a._limb(g, Vector3(sx * gap - r * 1.3, y + r * 0.95, z + r * 0.35), Vector3(sx * gap + r * 1.3, y + r * 0.80, z + r * 0.35), r * 0.16, r * 0.13, Color(0.12, 0.09, 0.08), 5, {"ink": 0.2})


static func _brow(a: HubArt, g: Node3D, y: float, z: float, gap: float, w: float, col: Color, tilt: float = 0.12) -> void:
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * (gap - w * 0.5), y - tilt * sx * 0.5, z), Vector3(sx * (gap + w * 0.5), y + tilt * sx * 0.5, z), 0.045, 0.03, col, 5, {"ink": 0.35})


static func _braid(a: HubArt, parent: Node3D, start: Vector3, segs: int, seg_len: float, r: float, col: Color, ring_col: Color = Color(0, 0, 0), dir: Vector3 = Vector3.DOWN) -> void:
	var p: Vector3 = start
	var d: Vector3 = dir.normalized()
	for i in segs:
		var p2: Vector3 = p + d * seg_len
		a._limb(parent, p, p2, r, r * 0.88, col if i % 2 == 0 else col.darkened(0.08), 7)
		if ring_col != Color(0, 0, 0) and i == segs - 2:
			a._torus(parent, (p + p2) * 0.5, r * 0.92, r * 1.25, ring_col, Vector3.ZERO, Vector3.ONE, {"rings": 10, "ring_segs": 5, "ink": 0.4})
		p = p2
	a._ball(parent, p + d * (r * 0.3), Vector3(r * 0.85, r * 0.85, r * 0.85), col, Vector3.ZERO, {"segs": 8})


static func _boot(a: HubArt, g: Node3D, x: float, col: Color, toe_col: Color, s: float = 1.0, z: float = 0.0) -> void:
	a._cyl(g, Vector3(x, 0.24 * s, z - 0.05), 0.17 * s, 0.15 * s, 0.46 * s, col, Vector3.ZERO, 10)
	a._ball(g, Vector3(x, 0.15 * s, z + 0.14 * s), Vector3(0.19, 0.15, 0.34) * s, toe_col, Vector3.ZERO, {"segs": 10})
	a._box(g, Vector3(x, 0.05 * s, z + 0.05 * s), Vector3(0.40, 0.10, 0.66) * s, Color(0.10, 0.09, 0.09), Vector3.ZERO, {"ink": 0.55})
	a._cyl(g, Vector3(x, 0.50 * s, z - 0.05), 0.20 * s, 0.18 * s, 0.10 * s, toe_col, Vector3.ZERO, 10, {"ink": 0.45})


static func _clasp(a: HubArt, g: Node3D, pos: Vector3, col: Color, glow: float = 0.0) -> void:
	a._ball(g, pos, Vector3(0.10, 0.10, 0.07), col, Vector3.ZERO, {"glow": glow, "ink": 0.35, "segs": 10})


# ================================================================ 铁匠·霍恩

static func _blacksmith(a: HubArt) -> Node3D:
	var g := Node3D.new()
	var skin: Color = Color(0.74, 0.53, 0.38)
	var skin_dk: Color = Color(0.60, 0.40, 0.27)
	var apron: Color = Color(0.37, 0.23, 0.13)
	var leather: Color = Color(0.27, 0.17, 0.10)
	var leather_hi: Color = Color(0.48, 0.31, 0.17)
	var shirt: Color = Color(0.25, 0.23, 0.24)
	var pants: Color = Color(0.19, 0.17, 0.17)
	var iron: Color = Color(0.30, 0.32, 0.38)
	var iron_hi: Color = Color(0.52, 0.54, 0.60)
	var beard: Color = Color(0.46, 0.21, 0.10)
	var beard_hi: Color = Color(0.62, 0.31, 0.15)
	var gold: Color = Color(0.82, 0.62, 0.25)

	# 靴子与腿
	for sx in [-1.0, 1.0]:
		_boot(a, g, sx * 0.29, leather, leather_hi, 1.08)
		a._limb(g, Vector3(sx * 0.29, 0.50, -0.05), Vector3(sx * 0.27, 0.88, 0.0), 0.20, 0.23, pants, 9)
		a._ball(g, Vector3(sx * 0.27, 0.68, 0.12), Vector3(0.19, 0.24, 0.13), leather_hi, Vector3.ZERO, {"segs": 8, "ink": 0.5})
	# 腰胯
	a._box(g, Vector3(0.0, 0.98, 0.0), Vector3(0.76, 0.34, 0.50), pants)
	a._torus(g, Vector3(0.0, 1.06, 0.0), 0.38, 0.50, leather, Vector3.ZERO, Vector3(1.0, 0.6, 0.78), {"rings": 16})
	a._box(g, Vector3(0.0, 1.06, 0.385), Vector3(0.24, 0.22, 0.09), gold, Vector3.ZERO, {"ink": 0.4})
	a._box(g, Vector3(0.0, 1.06, 0.43), Vector3(0.12, 0.11, 0.04), iron, Vector3.ZERO, {"ink": 0.3})
	# 躯干
	a._ball(g, Vector3(0.0, 1.36, 0.0), Vector3(0.56, 0.48, 0.40), shirt, Vector3.ZERO, {"segs": 12})
	# 皮围裙（胸兜 + 下摆 + 肩带）
	a._box(g, Vector3(0.0, 1.44, 0.37), Vector3(0.52, 0.44, 0.09), apron)
	a._box(g, Vector3(0.0, 1.03, 0.385), Vector3(0.72, 0.72, 0.10), apron)
	a._box(g, Vector3(0.0, 0.72, 0.40), Vector3(0.70, 0.30, 0.09), apron.darkened(0.10))
	a._box(g, Vector3(0.0, 1.44, 0.42), Vector3(0.22, 0.16, 0.05), leather_hi, Vector3.ZERO, {"ink": 0.45})
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.24, 1.62, 0.34), Vector3(sx * 0.31, 1.80, -0.06), 0.055, 0.055, leather, 6)
		a._ball(g, Vector3(sx * 0.26, 1.65, 0.36), Vector3(0.055, 0.055, 0.045), gold, Vector3.ZERO, {"ink": 0.35})
	# 肩、手臂
	for sx in [-1.0, 1.0]:
		a._ball(g, Vector3(sx * 0.60, 1.58, 0.02), Vector3(0.28, 0.25, 0.26), shirt, Vector3.ZERO, {"segs": 10})
		# 肩部皮护
		a._ball(g, Vector3(sx * 0.66, 1.66, 0.0), Vector3(0.26, 0.16, 0.25), leather, Vector3(0.0, 0.0, sx * -0.3), {"segs": 10})
		a._ball(g, Vector3(sx * 0.62, 1.56, 0.05), Vector3(0.075, 0.075, 0.06), gold, Vector3.ZERO, {"segs": 8})
		# 上臂（袖子卷起）
		a._limb(g, Vector3(sx * 0.62, 1.52, 0.02), Vector3(sx * 0.80, 1.24, 0.08), 0.22, 0.20, shirt, 9)
	# 左臂（-X）：下垂握锤；右臂（+X）：叉腰
	# 左前臂（裸露、粗壮）
	a._ball(g, Vector3(-0.80, 1.24, 0.08), Vector3(0.215, 0.21, 0.215), shirt, Vector3.ZERO, {"segs": 9})
	a._limb(g, Vector3(-0.81, 1.20, 0.10), Vector3(-0.84, 0.98, 0.28), 0.19, 0.165, skin, 9)
	a._ball(g, Vector3(-0.80, 1.13, 0.14), Vector3(0.20, 0.13, 0.20), skin_dk, Vector3.ZERO, {"segs": 9})
	a._cyl(g, Vector3(-0.84, 0.99, 0.29), 0.18, 0.17, 0.13, leather, Vector3(deg_to_rad(-28.0), 0.0, 0.0), 9)
	a._ball(g, Vector3(-0.85, 0.87, 0.36), Vector3(0.155, 0.145, 0.15), skin, Vector3.ZERO, {"segs": 9})
	# 锤子
	a._limb(g, Vector3(-0.84, 1.06, 0.33), Vector3(-0.98, 0.26, 0.62), 0.060, 0.068, Color(0.36, 0.24, 0.14), 7)
	a._limb(g, Vector3(-0.86, 0.96, 0.37), Vector3(-0.93, 0.60, 0.51), 0.072, 0.072, leather_hi, 7)
	a._box(g, Vector3(-1.00, 0.17, 0.66), Vector3(0.56, 0.28, 0.34), iron, Vector3(0.0, 0.35, -0.40), {"ink": 0.65})
	a._box(g, Vector3(-1.09, 0.15, 0.72), Vector3(0.14, 0.32, 0.38), iron_hi, Vector3(0.0, 0.35, -0.40), {"ink": 0.5})
	a._box(g, Vector3(-0.92, 0.19, 0.60), Vector3(0.14, 0.32, 0.38), iron_hi, Vector3(0.0, 0.35, -0.40), {"ink": 0.5})
	# 右臂（叉腰）
	a._ball(g, Vector3(0.80, 1.24, 0.06), Vector3(0.215, 0.21, 0.215), shirt, Vector3.ZERO, {"segs": 9})
	a._limb(g, Vector3(0.80, 1.18, 0.10), Vector3(0.62, 0.98, 0.24), 0.19, 0.17, skin, 9)
	a._ball(g, Vector3(0.77, 1.10, 0.14), Vector3(0.20, 0.13, 0.20), skin_dk, Vector3.ZERO, {"segs": 9})
	a._cyl(g, Vector3(0.57, 1.02, 0.27), 0.17, 0.17, 0.12, leather, Vector3(0.35, 0.0, 0.5), 9)
	a._ball(g, Vector3(0.48, 0.96, 0.33), Vector3(0.16, 0.15, 0.15), skin, Vector3.ZERO, {"segs": 9})
	# 脖子
	a._cyl(g, Vector3(0.0, 1.80, 0.0), 0.17, 0.20, 0.20, skin_dk, Vector3.ZERO, 10)
	# 头
	a._ball(g, Vector3(0.0, 1.96, 0.02), Vector3(0.255, 0.27, 0.24), skin, Vector3.ZERO, {"segs": 12})
	for sx in [-1.0, 1.0]:
		a._ball(g, Vector3(sx * 0.255, 1.96, 0.0), Vector3(0.065, 0.085, 0.055), skin, Vector3.ZERO, {"segs": 8})
	# 头巾 + 短发
	a._cyl(g, Vector3(0.0, 2.10, 0.0), 0.25, 0.27, 0.11, beard, Vector3.ZERO, 12)
	a._cyl(g, Vector3(0.0, 2.06, 0.0), 0.275, 0.275, 0.075, leather, Vector3.ZERO, 12, {"ink": 0.45})
	a._box(g, Vector3(0.0, 2.05, 0.27), Vector3(0.18, 0.10, 0.06), gold, Vector3.ZERO, {"ink": 0.35})
	a._ball(g, Vector3(0.0, 2.16, -0.03), Vector3(0.21, 0.11, 0.21), beard, Vector3.ZERO, {"segs": 10})
	# 眉眼鼻
	_brow(a, g, 2.01, 0.225, 0.115, 0.17, beard.darkened(0.12), 0.10)
	_eyes(a, g, 1.95, 0.215, 0.105, 0.040, Color(0.18, 0.12, 0.08))
	a._ball(g, Vector3(0.0, 1.90, 0.255), Vector3(0.075, 0.085, 0.075), skin_dk, Vector3.ZERO, {"segs": 8})
	# 大胡子 + 八字须 + 中央辫
	a._ball(g, Vector3(0.0, 1.76, 0.16), Vector3(0.31, 0.30, 0.23), beard, Vector3.ZERO, {"segs": 12})
	a._ball(g, Vector3(0.0, 1.62, 0.22), Vector3(0.24, 0.26, 0.17), beard_hi.darkened(0.15), Vector3.ZERO, {"segs": 10})
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.02, 1.84, 0.29), Vector3(sx * 0.20, 1.79, 0.25), 0.055, 0.035, beard_hi, 7)
		a._limb(g, Vector3(sx * 0.20, 1.79, 0.25), Vector3(sx * 0.28, 1.72, 0.19), 0.035, 0.02, beard_hi, 6)
		a._ball(g, Vector3(sx * 0.24, 1.66, 0.21), Vector3(0.13, 0.22, 0.12), beard, Vector3.ZERO, {"segs": 8})
	_braid(a, g, Vector3(0.0, 1.56, 0.26), 4, 0.16, 0.075, beard_hi.darkened(0.05), gold)
	# 左脸颊旧疤
	a._limb(g, Vector3(-0.16, 2.02, 0.175), Vector3(-0.17, 1.90, 0.20), 0.014, 0.010, Color(0.78, 0.54, 0.48), 4, {"ink": 0.1})
	return g


# ================================================================ 商人·巴扎

static func _merchant(a: HubArt) -> Node3D:
	var g := Node3D.new()
	var skin: Color = Color(0.84, 0.63, 0.44)
	var skin_dk: Color = Color(0.70, 0.48, 0.32)
	var tunic: Color = Color(0.76, 0.56, 0.20)
	var tunic_dk: Color = Color(0.56, 0.39, 0.13)
	var vest: Color = Color(0.22, 0.36, 0.20)
	var fabric: Color = Color(0.56, 0.44, 0.26)
	var fabric_hi: Color = Color(0.76, 0.64, 0.42)
	var leather: Color = Color(0.28, 0.18, 0.11)
	var leather_hi: Color = Color(0.46, 0.30, 0.17)
	var gold: Color = Color(0.90, 0.72, 0.28)
	var red: Color = Color(0.62, 0.16, 0.14)
	# 短腿与靴
	for sx in [-1.0, 1.0]:
		_boot(a, g, sx * 0.23, leather, leather_hi, 0.86)
		a._limb(g, Vector3(sx * 0.23, 0.36, -0.02), Vector3(sx * 0.21, 0.58, 0.0), 0.16, 0.19, tunic_dk, 9)
	# 圆滚滚的肚子（金黄外袍）
	a._ball(g, Vector3(0.0, 0.82, 0.04), Vector3(0.54, 0.50, 0.47), tunic, Vector3.ZERO, {"segs": 14})
	a._ball(g, Vector3(0.0, 0.66, 0.10), Vector3(0.48, 0.34, 0.44), tunic, Vector3.ZERO, {"segs": 12})
	# 绿色马甲两片
	for sx in [-1.0, 1.0]:
		a._ball(g, Vector3(sx * 0.30, 0.92, 0.22), Vector3(0.20, 0.34, 0.24), vest, Vector3(0.0, 0.0, sx * -0.12), {"segs": 9})
	a._ball(g, Vector3(0.0, 1.02, -0.10), Vector3(0.47, 0.36, 0.35), vest, Vector3.ZERO, {"segs": 10})
	# 腰带（系在肚子下）
	a._torus(g, Vector3(0.0, 0.58, 0.04), 0.44, 0.58, leather, Vector3.ZERO, Vector3(1.0, 0.55, 0.86), {"rings": 18})
	a._box(g, Vector3(0.0, 0.58, 0.505), Vector3(0.24, 0.20, 0.09), gold, Vector3.ZERO, {"ink": 0.4})
	a._box(g, Vector3(0.0, 0.58, 0.55), Vector3(0.11, 0.10, 0.04), red, Vector3.ZERO, {"ink": 0.3})
	# 腰包与钥匙串
	a._ball(g, Vector3(0.34, 0.52, 0.36), Vector3(0.17, 0.16, 0.12), leather_hi, Vector3.ZERO, {"segs": 9})
	a._box(g, Vector3(0.34, 0.61, 0.39), Vector3(0.24, 0.08, 0.13), leather)
	for i in 3:
		a._box(g, Vector3(-0.30 + 0.08 * float(i), 0.46, 0.42), Vector3(0.035, 0.14, 0.025), gold, Vector3(0.0, 0.0, 0.15), {"ink": 0.3})
	# 白衬衣领口与金链
	a._cyl(g, Vector3(0.0, 1.16, 0.02), 0.23, 0.32, 0.14, Color(0.86, 0.82, 0.72), Vector3.ZERO, 12)
	a._torus(g, Vector3(0.0, 1.10, 0.18), 0.20, 0.27, gold, Vector3(deg_to_rad(48.0), 0.0, 0.0), Vector3(1.0, 0.78, 1.0), {"rings": 16, "ink": 0.35})
	a._ball(g, Vector3(0.0, 1.00, 0.43), Vector3(0.10, 0.10, 0.055), gold, Vector3.ZERO, {"segs": 10, "glow": 0.25})
	a._ball(g, Vector3(0.0, 1.00, 0.47), Vector3(0.045, 0.045, 0.03), red, Vector3.ZERO, {"segs": 8})
	# 手臂
	# 右臂（-X）提着大钱袋/货袋
	a._ball(g, Vector3(-0.50, 1.06, 0.02), Vector3(0.22, 0.21, 0.22), tunic, Vector3.ZERO, {"segs": 10})
	a._limb(g, Vector3(-0.52, 1.02, 0.04), Vector3(-0.64, 0.80, 0.16), 0.18, 0.16, tunic, 9)
	a._limb(g, Vector3(-0.64, 0.80, 0.16), Vector3(-0.60, 0.64, 0.28), 0.15, 0.14, skin, 8)
	a._ball(g, Vector3(-0.60, 0.58, 0.31), Vector3(0.14, 0.13, 0.13), skin, Vector3.ZERO, {"segs": 8})
	# 货袋（肩上扛）
	a._ball(g, Vector3(-0.68, 0.38, 0.34), Vector3(0.32, 0.34, 0.30), fabric, Vector3(0.0, 0.0, 0.12), {"segs": 12})
	a._ball(g, Vector3(-0.68, 0.58, 0.32), Vector3(0.15, 0.13, 0.15), fabric, Vector3.ZERO, {"segs": 8})
	a._box(g, Vector3(-0.68, 0.60, 0.32), Vector3(0.27, 0.06, 0.27), leather, Vector3.ZERO, {"ink": 0.4})
	a._limb(g, Vector3(-0.68, 0.62, 0.32), Vector3(-0.45, 0.98, 0.16), 0.045, 0.045, leather, 6)
	# 左臂（+X）举起一枚金币
	a._ball(g, Vector3(0.50, 1.06, 0.02), Vector3(0.22, 0.21, 0.22), tunic, Vector3.ZERO, {"segs": 10})
	a._limb(g, Vector3(0.52, 1.04, 0.04), Vector3(0.68, 0.92, 0.22), 0.18, 0.155, tunic, 9)
	a._limb(g, Vector3(0.68, 0.92, 0.22), Vector3(0.70, 1.10, 0.34), 0.145, 0.13, skin, 8)
	a._ball(g, Vector3(0.70, 1.15, 0.38), Vector3(0.145, 0.135, 0.14), skin, Vector3.ZERO, {"segs": 8})
	# 金币（拇指与食指捏着，发光）
	a._cyl(g, Vector3(0.72, 1.27, 0.40), 0.13, 0.13, 0.045, gold, Vector3(deg_to_rad(78.0), 0.0, 0.35), 14, {"glow": 0.55, "ink": 0.4})
	a._cyl(g, Vector3(0.72, 1.27, 0.405), 0.085, 0.085, 0.055, gold.lightened(0.18), Vector3(deg_to_rad(78.0), 0.0, 0.35), 12, {"glow": 0.75, "ink": 0.3})
	for i in 3:
		var cc := _ball_glow_c(a, Vector3(0.72 + 0.20 * sin(float(i) * 2.2), 1.44 + 0.10 * float(i), 0.42), 0.045, gold)
		g.add_child(cc)
		a._add_float(cc, 0.08, 1.4 + 0.2 * float(i), 0.0)
	# 头
	a._cyl(g, Vector3(0.0, 1.23, 0.0), 0.14, 0.18, 0.12, skin_dk, Vector3.ZERO, 10)
	a._ball(g, Vector3(0.0, 1.31, 0.02), Vector3(0.235, 0.235, 0.22), skin, Vector3.ZERO, {"segs": 12})
	for sx in [-1.0, 1.0]:
		a._ball(g, Vector3(sx * 0.235, 1.31, 0.0), Vector3(0.06, 0.075, 0.05), skin, Vector3.ZERO, {"segs": 8})
	# 圆脸颊与红润鼻子
	for sx in [-1.0, 1.0]:
		a._ball(g, Vector3(sx * 0.13, 1.25, 0.19), Vector3(0.10, 0.085, 0.085), skin, Vector3.ZERO, {"segs": 8})
	a._ball(g, Vector3(0.0, 1.29, 0.235), Vector3(0.065, 0.06, 0.07), Color(0.80, 0.50, 0.38), Vector3.ZERO, {"segs": 8})
	# 笑眼与眉
	_brow(a, g, 1.37, 0.20, 0.10, 0.14, Color(0.30, 0.19, 0.10), 0.10)
	_eyes(a, g, 1.32, 0.195, 0.092, 0.034, Color(0.16, 0.11, 0.07))
	# 小胡子
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.01, 1.235, 0.245), Vector3(sx * 0.14, 1.22, 0.225), 0.045, 0.03, Color(0.30, 0.19, 0.10), 6)
		a._limb(g, Vector3(sx * 0.14, 1.22, 0.225), Vector3(sx * 0.22, 1.25, 0.18), 0.03, 0.015, Color(0.30, 0.19, 0.10), 5)
	# 微笑嘴
	a._limb(g, Vector3(-0.09, 1.185, 0.205), Vector3(0.0, 1.165, 0.235), 0.022, 0.022, Color(0.34, 0.14, 0.12), 5, {"ink": 0.25})
	a._limb(g, Vector3(0.0, 1.165, 0.235), Vector3(0.09, 1.185, 0.205), 0.022, 0.022, Color(0.34, 0.14, 0.12), 5, {"ink": 0.25})
	# 头发 + 宽檐软帽（金黄）+ 红羽毛
	a._ball(g, Vector3(0.0, 1.39, -0.02), Vector3(0.225, 0.16, 0.225), Color(0.26, 0.17, 0.10), Vector3.ZERO, {"segs": 10})
	a._cyl(g, Vector3(0.0, 1.46, -0.01), 0.40, 0.43, 0.06, fabric_hi, Vector3(0.0, 0.0, 0.08), 16)
	a._cyl(g, Vector3(0.02, 1.52, -0.02), 0.22, 0.255, 0.15, tunic, Vector3(0.0, 0.0, 0.08), 12)
	a._cyl(g, Vector3(0.025, 1.50, -0.02), 0.248, 0.25, 0.055, leather, Vector3(0.0, 0.0, 0.08), 12, {"ink": 0.45})
	a._box(g, Vector3(0.20, 1.52, 0.18), Vector3(0.10, 0.12, 0.05), gold, Vector3(0.0, 0.4, 0.15), {"ink": 0.35})
	# 红羽毛
	a._limb(g, Vector3(0.16, 1.54, -0.04), Vector3(0.44, 1.69, -0.22), 0.035, 0.02, red, 6)
	a._ball(g, Vector3(0.45, 1.70, -0.23), Vector3(0.14, 0.07, 0.04), red, Vector3(0.0, 0.5, 0.55), {"segs": 8})
	return g


static func _ball_glow_c(a: HubArt, pos: Vector3, r: float, col: Color) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	a._ball_glow(n, Vector3.ZERO, Vector3(r, r, r), col, 1.8)
	return n


# ================================================================ 游侠·艾琳

static func _ranger(a: HubArt) -> Node3D:
	var g := Node3D.new()
	var skin: Color = Color(0.86, 0.67, 0.52)
	var skin_dk: Color = Color(0.72, 0.53, 0.40)
	var green: Color = Color(0.21, 0.38, 0.20)
	var green_hi: Color = Color(0.36, 0.56, 0.29)
	var leaf: Color = Color(0.52, 0.72, 0.30)
	var leather: Color = Color(0.35, 0.24, 0.14)
	var leather_hi: Color = Color(0.52, 0.36, 0.20)
	var cloth: Color = Color(0.62, 0.56, 0.42)
	var gold: Color = Color(0.84, 0.68, 0.30)
	var hair: Color = Color(0.44, 0.20, 0.11)
	var hair_hi: Color = Color(0.60, 0.30, 0.15)

	# 长靴与腿
	for sx in [-1.0, 1.0]:
		_boot(a, g, sx * 0.17, leather, leather_hi, 0.96)
		a._cyl(g, Vector3(sx * 0.17, 0.72, -0.02), 0.145, 0.125, 0.42, Color(0.20, 0.19, 0.16), Vector3.ZERO, 9)
		a._ball(g, Vector3(sx * 0.17, 0.92, 0.04), Vector3(0.145, 0.13, 0.14), leather_hi, Vector3.ZERO, {"segs": 8})
		a._limb(g, Vector3(sx * 0.17, 0.96, 0.0), Vector3(sx * 0.16, 1.14, 0.0), 0.155, 0.175, leather, 9)
	# 短裙甲（前片 + 侧片 + 后摆）
	a._cyl(g, Vector3(0.0, 1.02, 0.0), 0.34, 0.42, 0.34, green, Vector3.ZERO, 12)
	for i in 5:
		var ang: float = lerp(-0.95, 0.95, float(i) / 4.0) + PI
		var ang2: float = lerp(-0.8, 0.8, float(i) / 4.0)
		var c: float = cos(ang2)
		var s: float = sin(ang2)
		a._box(g, Vector3(s * 0.30, 0.96, c * 0.34), Vector3(0.18, 0.38, 0.06), green_hi if i % 2 == 0 else green, Vector3(0.0, -ang2, 0.0), {"ink": 0.55})
	# 腰带、斜挎带与小包
	a._torus(g, Vector3(0.0, 1.16, 0.0), 0.29, 0.37, leather, Vector3.ZERO, Vector3(1.0, 0.65, 0.82), {"rings": 16})
	a._box(g, Vector3(0.0, 1.16, 0.32), Vector3(0.18, 0.15, 0.075), gold, Vector3.ZERO, {"ink": 0.4})
	a._limb(g, Vector3(-0.24, 1.72, 0.18), Vector3(0.28, 1.10, 0.24), 0.045, 0.045, leather, 6)
	a._ball(g, Vector3(0.30, 1.08, 0.22), Vector3(0.13, 0.15, 0.10), leather_hi, Vector3.ZERO, {"segs": 8})
	# 躯干（轻甲）
	a._ball(g, Vector3(0.0, 1.42, 0.0), Vector3(0.36, 0.36, 0.27), green, Vector3.ZERO, {"segs": 12})
	a._box(g, Vector3(0.0, 1.50, 0.22), Vector3(0.46, 0.34, 0.10), leather, Vector3.ZERO, {"ink": 0.55})
	a._box(g, Vector3(0.0, 1.49, 0.275), Vector3(0.28, 0.20, 0.06), leather_hi, Vector3.ZERO, {"ink": 0.45})
	a._ball(g, Vector3(0.0, 1.64, 0.255), Vector3(0.11, 0.11, 0.055), green_hi, Vector3.ZERO, {"segs": 8})
	_clasp(a, g, Vector3(0.0, 1.64, 0.31), gold, 0.1)
	# 披风（垂到小腿，后摆分片）
	a._box(g, Vector3(0.0, 1.20, -0.30), Vector3(0.72, 1.46, 0.10), green.darkened(0.08), Vector3(0.10, 0.0, 0.0), {"ink": 0.6})
	a._prism(g, Vector3(0.0, 0.44, -0.43), Vector3(0.74, 0.42, 0.10), green.darkened(0.14), Vector3(0.0, 0.0, PI), {"ink": 0.6})
	for sx in [-1.0, 1.0]:
		a._box(g, Vector3(sx * 0.34, 1.54, -0.22), Vector3(0.24, 0.40, 0.16), green_hi, Vector3(0.0, 0.0, sx * -0.14), {"ink": 0.55})
		# 披风肩扣金叶
		_clasp(a, g, Vector3(sx * 0.27, 1.69, 0.10), gold, 0.1)
	# 兜帽（垂在脑后）+ 领口
	a._torus(g, Vector3(0.0, 1.74, -0.02), 0.19, 0.30, green_hi, Vector3.ZERO, Vector3(1.0, 0.72, 1.0), {"rings": 16})
	a._ball(g, Vector3(0.0, 1.80, -0.22), Vector3(0.30, 0.30, 0.22), green, Vector3(0.0, 0.0, 0.0), {"segs": 12})
	# 手臂
	# 右臂（-X）自然下垂搭在腰侧
	a._ball(g, Vector3(-0.38, 1.62, 0.02), Vector3(0.17, 0.16, 0.17), green, Vector3.ZERO, {"segs": 9})
	a._limb(g, Vector3(-0.40, 1.58, 0.02), Vector3(-0.48, 1.34, 0.06), 0.135, 0.12, green, 8)
	a._limb(g, Vector3(-0.48, 1.34, 0.06), Vector3(-0.38, 1.13, 0.20), 0.115, 0.10, leather, 8)
	a._cyl(g, Vector3(-0.36, 1.09, 0.23), 0.11, 0.11, 0.12, leather_hi, Vector3(0.2, 0.0, 0.6), 8)
	a._ball(g, Vector3(-0.31, 1.05, 0.27), Vector3(0.10, 0.10, 0.10), skin, Vector3.ZERO, {"segs": 8})
	# 左臂（+X）握长弓
	a._ball(g, Vector3(0.38, 1.62, 0.02), Vector3(0.17, 0.16, 0.17), green, Vector3.ZERO, {"segs": 9})
	a._limb(g, Vector3(0.40, 1.58, 0.02), Vector3(0.52, 1.36, 0.12), 0.135, 0.12, green, 8)
	a._limb(g, Vector3(0.52, 1.36, 0.12), Vector3(0.54, 1.22, 0.26), 0.115, 0.10, leather, 8)
	a._ball(g, Vector3(0.54, 1.18, 0.29), Vector3(0.105, 0.10, 0.105), skin, Vector3.ZERO, {"segs": 8})
	# 长弓（立于身侧）
	var bow_g := a._grp(g, Vector3(0.56, 1.20, 0.30), 0.22)
	var wood: Color = Color(0.40, 0.27, 0.14)
	var prev := Vector3(0.0, 0.92, 0.0)
	var pts: Array = [Vector3(0.0, 0.92, 0.0), Vector3(-0.16, 0.62, 0.0), Vector3(-0.20, 0.30, 0.0), Vector3(-0.14, -0.04, 0.0),
		Vector3(0.04, -0.34, 0.0), Vector3(0.20, -0.60, 0.0), Vector3(0.22, -0.86, 0.0)]
	for i in range(1, pts.size()):
		var p: Vector3 = pts[i]
		a._limb(bow_g, prev, p, 0.055 - 0.006 * float(i), 0.050 - 0.006 * float(i), wood if i != 2 and i != 5 else leaf.darkened(0.20), 7)
		prev = p
	a._limb(bow_g, Vector3(0.0, 0.92, 0.0), Vector3(0.22, -0.86, 0.0), 0.012, 0.012, Color(0.88, 0.85, 0.74), 5, {"ink": 0.35})
	a._cyl(bow_g, Vector3(-0.20, 0.22, 0.0), 0.065, 0.065, 0.26, leather, Vector3.ZERO, 8)
	a._ball(bow_g, Vector3(-0.21, 0.22, 0.05), Vector3(0.065, 0.065, 0.055), gold, Vector3.ZERO, {"segs": 8})
	a._ball(bow_g, Vector3(0.0, 0.95, 0.0), Vector3(0.08, 0.07, 0.05), leaf, Vector3(0.0, 0.0, 0.4))
	a._ball(bow_g, Vector3(0.22, -0.89, 0.0), Vector3(0.08, 0.07, 0.05), leaf, Vector3(0.0, 0.0, -0.4))
	# 箭袋（右后肩）
	var quiver := a._grp(g, Vector3(-0.26, 1.48, -0.32), 0.0)
	quiver.rotation.z = 0.34
	quiver.rotation.x = -0.16
	a._cyl(quiver, Vector3(0.0, 0.0, 0.0), 0.15, 0.13, 0.68, leather, Vector3.ZERO, 10)
	a._cyl(quiver, Vector3(0.0, 0.30, 0.0), 0.16, 0.155, 0.08, leather_hi, Vector3.ZERO, 10, {"ink": 0.45})
	a._torus(quiver, Vector3(0.0, -0.14, 0.0), 0.125, 0.155, gold * 0.8, Vector3.ZERO, Vector3.ONE, {"rings": 12, "ink": 0.4})
	for i in 3:
		var off: float = float(i - 1) * 0.065
		a._cyl(quiver, Vector3(off, 0.48, 0.02 * float(i % 2)), 0.018, 0.018, 0.46, Color(0.62, 0.50, 0.32), Vector3.ZERO, 5, {"ink": 0.4})
		a._prism(quiver, Vector3(off, 0.74, 0.02 * float(i % 2)), Vector3(0.11, 0.19, 0.035), cloth, Vector3(0.0, 0.0, PI), {"ink": 0.45})
		a._prism(quiver, Vector3(off + 0.08, 0.72, 0.02), Vector3(0.09, 0.16, 0.03), leaf, Vector3(0.0, 0.0, PI), {"ink": 0.4})
	# 脖子与头
	a._cyl(g, Vector3(0.0, 1.80, 0.0), 0.105, 0.125, 0.16, skin_dk, Vector3.ZERO, 10)
	a._ball(g, Vector3(0.0, 1.96, 0.02), Vector3(0.205, 0.225, 0.195), skin, Vector3.ZERO, {"segs": 12})
	# 精灵尖耳
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.19, 1.98, 0.0), Vector3(sx * 0.35, 2.07, -0.06), 0.060, 0.028, skin, 7)
		a._limb(g, Vector3(sx * 0.35, 2.07, -0.06), Vector3(sx * 0.44, 2.13, -0.10), 0.028, 0.008, skin_dk, 6)
		a._ball(g, Vector3(sx * 0.19, 1.98, 0.0), Vector3(0.055, 0.065, 0.045), skin, Vector3.ZERO, {"segs": 7})
	# 头发：刘海 + 头顶 + 垂在左胸的长辫
	a._ball(g, Vector3(0.0, 2.05, -0.02), Vector3(0.22, 0.19, 0.22), hair, Vector3.ZERO, {"segs": 12})
	a._ball(g, Vector3(0.0, 1.98, -0.14), Vector3(0.215, 0.27, 0.16), hair, Vector3.ZERO, {"segs": 10})
	for i in 5:
		var x: float = -0.16 + 0.08 * float(i)
		a._limb(g, Vector3(x, 2.08, 0.14), Vector3(x * 1.35, 1.90 - 0.04 * float(i % 2), 0.205), 0.052, 0.032, hair_hi if i % 2 == 0 else hair, 7)
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.19, 2.02, 0.05), Vector3(sx * 0.24, 1.72, 0.06), 0.055, 0.035, hair, 7)
	# 长辫（从左肩垂到腰前）
	var braid_start := Vector3(-0.18, 1.80, 0.12)
	var bp := braid_start
	for i in 6:
		var p2 := bp + Vector3(0.03 * (1.0 if i < 3 else -1.0), -0.16, 0.03)
		a._limb(g, bp, p2, 0.070, 0.060, hair if i % 2 == 0 else hair_hi, 7)
		if i == 4:
			a._cyl(g, p2, 0.062, 0.062, 0.05, gold, Vector3.ZERO, 8)
		bp = p2
	a._ball(g, bp + Vector3(0.0, -0.06, 0.01), Vector3(0.055, 0.09, 0.05), hair_hi, Vector3.ZERO, {"segs": 8})
	# 五官
	_brow(a, g, 2.015, 0.185, 0.095, 0.13, hair.darkened(0.1), 0.06)
	_eyes(a, g, 1.96, 0.175, 0.090, 0.036, Color(0.24, 0.52, 0.24))
	a._ball(g, Vector3(0.0, 1.91, 0.205), Vector3(0.032, 0.045, 0.040), skin_dk, Vector3.ZERO, {"segs": 7})
	a._limb(g, Vector3(-0.055, 1.845, 0.185), Vector3(0.055, 1.845, 0.185), 0.020, 0.020, Color(0.66, 0.30, 0.28), 5, {"ink": 0.3})
	return g


# ================================================================ 工匠·杜林

static func _artisan(a: HubArt) -> Node3D:
	var g := Node3D.new()
	var skin: Color = Color(0.74, 0.55, 0.42)
	var skin_dk: Color = Color(0.58, 0.41, 0.31)
	var tunic: Color = Color(0.28, 0.36, 0.48)
	var tunic_hi: Color = Color(0.42, 0.52, 0.66)
	var leather: Color = Color(0.33, 0.21, 0.13)
	var leather_hi: Color = Color(0.50, 0.33, 0.19)
	var pants: Color = Color(0.21, 0.22, 0.25)
	var iron: Color = Color(0.34, 0.37, 0.44)
	var iron_hi: Color = Color(0.56, 0.60, 0.68)
	var beard: Color = Color(0.55, 0.40, 0.26)
	var beard_hi: Color = Color(0.70, 0.55, 0.38)
	var gold: Color = Color(0.86, 0.65, 0.25)
	var rune: Color = Color(0.48, 0.78, 1.0)

	# 粗短腿与大靴
	for sx in [-1.0, 1.0]:
		_boot(a, g, sx * 0.27, leather, leather_hi, 1.06)
		a._limb(g, Vector3(sx * 0.27, 0.48, -0.04), Vector3(sx * 0.26, 0.76, 0.0), 0.21, 0.23, pants, 9)
		a._ball(g, Vector3(sx * 0.26, 0.58, 0.14), Vector3(0.19, 0.22, 0.13), leather_hi, Vector3.ZERO, {"segs": 8, "ink": 0.5})
	# 胯与腰带
	a._box(g, Vector3(0.0, 0.86, 0.0), Vector3(0.76, 0.34, 0.52), pants)
	a._torus(g, Vector3(0.0, 0.94, 0.0), 0.40, 0.54, leather, Vector3.ZERO, Vector3(1.0, 0.58, 0.80), {"rings": 18})
	a._box(g, Vector3(0.0, 0.94, 0.415), Vector3(0.26, 0.24, 0.09), gold, Vector3.ZERO, {"ink": 0.4})
	a._box(g, Vector3(0.0, 0.94, 0.46), Vector3(0.14, 0.14, 0.045), rune, Vector3(0.0, 0.0, PI * 0.25), {"glow": 1.4, "ink": 0.15})
	# 身体（宽厚）
	a._ball(g, Vector3(0.0, 1.20, 0.0), Vector3(0.58, 0.48, 0.42), tunic, Vector3.ZERO, {"segs": 14})
	# 皮围裙
	a._box(g, Vector3(0.0, 1.26, 0.39), Vector3(0.48, 0.40, 0.09), leather)
	a._box(g, Vector3(0.0, 0.92, 0.405), Vector3(0.66, 0.60, 0.10), leather)
	a._box(g, Vector3(0.0, 0.68, 0.42), Vector3(0.64, 0.24, 0.09), leather.darkened(0.10))
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.22, 1.44, 0.36), Vector3(sx * 0.30, 1.62, -0.05), 0.050, 0.050, leather, 6)
	# 工具腰带挂件：小锤、凿子、皮袋
	a._limb(g, Vector3(-0.44, 0.92, 0.26), Vector3(-0.47, 0.66, 0.34), 0.042, 0.042, _wood_col(), 6)
	a._box(g, Vector3(-0.47, 0.62, 0.35), Vector3(0.22, 0.14, 0.16), iron, Vector3(0.0, 0.2, 0.1))
	a._limb(g, Vector3(0.46, 0.92, 0.22), Vector3(0.49, 0.66, 0.28), 0.030, 0.030, iron_hi, 6)
	a._ball(g, Vector3(0.47, 0.67, 0.23), Vector3(0.14, 0.16, 0.10), leather_hi, Vector3.ZERO, {"segs": 8})
	# 单肩皮甲 + 背面工具卷
	a._ball(g, Vector3(-0.64, 1.48, 0.02), Vector3(0.27, 0.15, 0.25), leather, Vector3(0.0, 0.0, 0.30), {"segs": 10})
	a._ball(g, Vector3(-0.60, 1.40, 0.04), Vector3(0.075, 0.075, 0.06), gold, Vector3.ZERO, {"segs": 8})
	a._cyl(g, Vector3(0.0, 1.22, -0.42), 0.16, 0.16, 0.68, leather, Vector3(0.0, 0.0, PI * 0.5), 10)
	a._cyl(g, Vector3(-0.22, 1.22, -0.42), 0.175, 0.175, 0.07, leather_hi, Vector3(0.0, 0.0, PI * 0.5), 10, {"ink": 0.45})
	a._cyl(g, Vector3(0.22, 1.22, -0.42), 0.175, 0.175, 0.07, leather_hi, Vector3(0.0, 0.0, PI * 0.5), 10, {"ink": 0.45})
	a._limb(g, Vector3(-0.34, 1.20, -0.42), Vector3(-0.46, 1.04, -0.36), 0.028, 0.028, iron_hi, 5)
	a._limb(g, Vector3(0.34, 1.20, -0.42), Vector3(0.46, 1.06, -0.36), 0.028, 0.028, iron_hi, 5)
	# 手臂
	# 右臂（-X）叉腰
	a._ball(g, Vector3(-0.58, 1.42, 0.0), Vector3(0.24, 0.22, 0.23), tunic, Vector3.ZERO, {"segs": 10})
	a._limb(g, Vector3(-0.60, 1.38, 0.02), Vector3(-0.74, 1.14, 0.10), 0.21, 0.18, tunic, 9)
	a._cyl(g, Vector3(-0.72, 1.14, 0.10), 0.195, 0.195, 0.10, tunic_hi, Vector3(2.5, 0.0, 0.3), 9, {"ink": 0.45})
	a._limb(g, Vector3(-0.72, 1.12, 0.12), Vector3(-0.54, 0.95, 0.26), 0.17, 0.15, leather, 8)
	a._ball(g, Vector3(-0.48, 0.92, 0.30), Vector3(0.16, 0.15, 0.15), leather_hi, Vector3.ZERO, {"segs": 9})
	# 左臂（+X）握着大号锻钳
	a._ball(g, Vector3(0.58, 1.42, 0.0), Vector3(0.24, 0.22, 0.23), tunic, Vector3.ZERO, {"segs": 10})
	a._limb(g, Vector3(0.60, 1.38, 0.02), Vector3(0.78, 1.16, 0.14), 0.21, 0.18, tunic, 9)
	a._cyl(g, Vector3(0.77, 1.16, 0.14), 0.195, 0.195, 0.10, tunic_hi, Vector3(2.6, 0.0, -0.2), 9, {"ink": 0.45})
	a._limb(g, Vector3(0.77, 1.14, 0.16), Vector3(0.74, 0.92, 0.32), 0.17, 0.15, leather, 8)
	a._ball(g, Vector3(0.74, 0.86, 0.37), Vector3(0.16, 0.15, 0.15), leather_hi, Vector3.ZERO, {"segs": 9})
	# 锻钳
	a._limb(g, Vector3(0.69, 0.94, 0.38), Vector3(0.56, 0.26, 0.58), 0.042, 0.038, iron, 6)
	a._limb(g, Vector3(0.79, 0.94, 0.38), Vector3(0.76, 0.28, 0.62), 0.042, 0.038, iron_hi, 6)
	a._limb(g, Vector3(0.56, 0.26, 0.58), Vector3(0.60, 0.18, 0.66), 0.040, 0.028, iron_hi, 5)
	a._limb(g, Vector3(0.76, 0.28, 0.62), Vector3(0.74, 0.16, 0.66), 0.040, 0.028, iron_hi, 5)
	a._box(g, Vector3(0.67, 0.46, 0.56), Vector3(0.16, 0.14, 0.12), rune, Vector3(0.25, 0.0, 0.2), {"glow": 1.6, "ink": 0.15})
	# 脖子
	a._cyl(g, Vector3(0.0, 1.60, 0.0), 0.18, 0.21, 0.18, skin_dk, Vector3.ZERO, 10)
	# 头
	a._ball(g, Vector3(0.0, 1.75, 0.03), Vector3(0.27, 0.27, 0.25), skin, Vector3.ZERO, {"segs": 12})
	for sx in [-1.0, 1.0]:
		a._ball(g, Vector3(sx * 0.27, 1.75, 0.0), Vector3(0.065, 0.085, 0.055), skin, Vector3.ZERO, {"segs": 8})
	# 矮人圆盔（带铆钉与蓝宝石）
	a._cyl(g, Vector3(0.0, 1.90, 0.0), 0.26, 0.285, 0.18, iron, Vector3.ZERO, 14)
	a._ball(g, Vector3(0.0, 2.00, -0.01), Vector3(0.265, 0.17, 0.265), iron, Vector3.ZERO, {"segs": 12})
	a._cyl(g, Vector3(0.0, 1.84, 0.0), 0.305, 0.305, 0.075, gold * 0.85, Vector3.ZERO, 14, {"ink": 0.45})
	for i in 6:
		var ang: float = float(i) * TAU / 6.0
		a._ball(g, Vector3(cos(ang) * 0.305, 1.84, sin(ang) * 0.305), Vector3(0.035, 0.035, 0.035), iron_hi, Vector3.ZERO, {"segs": 6})
	a._ball(g, Vector3(0.0, 1.90, 0.285), Vector3(0.075, 0.075, 0.055), rune, Vector3.ZERO, {"glow": 1.3, "ink": 0.2, "segs": 9})
	# 眉眼鼻
	_brow(a, g, 1.81, 0.24, 0.12, 0.18, beard.darkened(0.2), 0.10)
	_eyes(a, g, 1.75, 0.225, 0.105, 0.040, Color(0.26, 0.36, 0.48))
	a._ball(g, Vector3(0.0, 1.69, 0.27), Vector3(0.085, 0.09, 0.08), skin_dk, Vector3.ZERO, {"segs": 8})
	# 大胡子分两股长辫（金环）
	a._ball(g, Vector3(0.0, 1.56, 0.18), Vector3(0.30, 0.24, 0.23), beard, Vector3.ZERO, {"segs": 12})
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.02, 1.64, 0.31), Vector3(sx * 0.24, 1.58, 0.27), 0.065, 0.040, beard_hi, 7)
		a._limb(g, Vector3(sx * 0.24, 1.58, 0.27), Vector3(sx * 0.34, 1.48, 0.18), 0.040, 0.022, beard_hi, 6)
		_braid(a, g, Vector3(sx * 0.16, 1.42, 0.25), 4, 0.17, 0.068, beard_hi if sx > 0.0 else beard, gold, Vector3(sx * 0.06, -1.0, 0.04))
	return g


static func _wood_col() -> Color:
	return Color(0.38, 0.25, 0.14)


# ================================================================ 女巫·莫甘娜

static func _witch(a: HubArt) -> Node3D:
	var g := Node3D.new()
	var skin: Color = Color(0.84, 0.76, 0.86)
	var skin_dk: Color = Color(0.66, 0.56, 0.74)
	var robe: Color = Color(0.24, 0.14, 0.34)
	var robe_hi: Color = Color(0.38, 0.22, 0.52)
	var robe_dk: Color = Color(0.13, 0.08, 0.20)
	var cloth: Color = Color(0.46, 0.32, 0.60)
	var gold: Color = Color(0.80, 0.62, 0.32)
	var hair: Color = Color(0.74, 0.70, 0.84)
	var hair_dk: Color = Color(0.55, 0.48, 0.68)
	var glow: Color = Color(0.74, 0.42, 1.0)
	var glow_hi: Color = Color(0.90, 0.66, 1.0)
	var leather: Color = Color(0.19, 0.12, 0.24)

	# 长袍（下摆到地面，多层破边）
	a._cyl(g, Vector3(0.0, 0.48, 0.0), 0.42, 0.62, 0.96, robe, Vector3.ZERO, 12)
	a._cyl(g, Vector3(0.0, 0.24, 0.0), 0.55, 0.68, 0.50, robe_dk, Vector3.ZERO, 12)
	for i in 9:
		var ang: float = float(i) * TAU / 9.0
		var h: float = 0.30 + 0.10 * sin(float(i) * 2.3)
		a._box(g, Vector3(cos(ang) * 0.60, 0.08 + h * 0.5, sin(ang) * 0.60), Vector3(0.22, h + 0.18, 0.07),
			robe if i % 2 == 0 else robe_dk, Vector3(0.0, -ang + PI * 0.5, 0.0), {"ink": 0.55})
	# 前襟布条与金边
	a._box(g, Vector3(0.0, 0.62, 0.47), Vector3(0.22, 0.80, 0.06), cloth, Vector3(-0.08, 0.0, 0.0), {"ink": 0.5})
	a._box(g, Vector3(0.0, 1.04, 0.40), Vector3(0.26, 0.10, 0.06), gold, Vector3.ZERO, {"ink": 0.4})
	# 腰封（束腰）
	a._cyl(g, Vector3(0.0, 1.00, 0.0), 0.30, 0.38, 0.32, leather, Vector3.ZERO, 12)
	for i in 3:
		a._box(g, Vector3(0.0, 0.90 + 0.10 * float(i), 0.335), Vector3(0.28 - 0.03 * float(i), 0.035, 0.04), gold, Vector3.ZERO, {"ink": 0.35})
	a._ball(g, Vector3(0.0, 1.00, 0.37), Vector3(0.075, 0.075, 0.055), glow, Vector3.ZERO, {"glow": 1.5, "ink": 0.2, "segs": 8})
	# 上身
	a._ball(g, Vector3(0.0, 1.30, 0.0), Vector3(0.34, 0.32, 0.25), robe_hi, Vector3.ZERO, {"segs": 12})
	a._cyl(g, Vector3(0.0, 1.52, 0.0), 0.19, 0.30, 0.16, robe_hi, Vector3.ZERO, 12)
	a._ball(g, Vector3(0.0, 1.46, 0.20), Vector3(0.12, 0.13, 0.08), robe, Vector3.ZERO, {"segs": 10})
	# 披肩（宽大破边斗篷领）
	a._ball(g, Vector3(0.0, 1.52, 0.0), Vector3(0.55, 0.20, 0.42), robe_dk, Vector3.ZERO, {"segs": 14})
	for i in 7:
		var a2: float = lerp(-1.25, 1.25, float(i) / 6.0) + PI
		var sx: float = sin(a2)
		var sz: float = cos(a2)
		a._limb(g, Vector3(sx * 0.50, 1.50, sz * 0.36), Vector3(sx * 0.58, 1.18 + 0.04 * float(i % 2), sz * 0.44), 0.085, 0.025, robe_dk, 6, {"ink": 0.55})
	for sx2 in [-1.0, 1.0]:
		a._box(g, Vector3(sx2 * 0.52, 1.44, 0.02), Vector3(0.26, 0.44, 0.34), robe_dk, Vector3(0.0, 0.0, sx2 * -0.10), {"ink": 0.55})
		_clasp(a, g, Vector3(sx2 * 0.36, 1.56, 0.24), gold, 0.1)
	# 项链与药瓶
	a._torus(g, Vector3(0.0, 1.40, 0.16), 0.16, 0.20, gold * 0.8, Vector3(1.05, 0.0, 0.0), Vector3(1.0, 0.8, 1.0), {"rings": 14, "ink": 0.35})
	a._cyl(g, Vector3(0.0, 1.26, 0.34), 0.045, 0.065, 0.17, Color(0.44, 0.92, 0.86), Vector3.ZERO, 8, {"glow": 0.9, "ink": 0.3})
	a._cyl(g, Vector3(0.0, 1.36, 0.34), 0.025, 0.030, 0.07, leather, Vector3.ZERO, 6)
	# 左臂（+X）托着悬浮魔焰
	a._ball(g, Vector3(0.36, 1.42, 0.02), Vector3(0.19, 0.17, 0.18), robe_hi, Vector3.ZERO, {"segs": 10})
	a._limb(g, Vector3(0.38, 1.38, 0.04), Vector3(0.54, 1.22, 0.14), 0.16, 0.18, robe, 8)
	# 喇叭宽袖
	a._limb(g, Vector3(0.52, 1.24, 0.12), Vector3(0.58, 1.10, 0.30), 0.22, 0.15, cloth, 9, {"ink": 0.55})
	a._cyl(g, Vector3(0.56, 1.18, 0.22), 0.225, 0.13, 0.14, robe_dk, Vector3(deg_to_rad(58.0), 0.0, 0.25), 9, {"ink": 0.5})
	a._ball(g, Vector3(0.61, 1.13, 0.38), Vector3(0.09, 0.075, 0.11), skin, Vector3.ZERO, {"segs": 8})
	for i in 3:
		a._limb(g, Vector3(0.61 + 0.05 * float(i - 1), 1.13, 0.43), Vector3(0.61 + 0.07 * float(i - 1), 1.17, 0.49), 0.022, 0.015, skin, 5)
	# 掌心魔焰
	var orb := a._grp(g, Vector3(0.62, 1.32, 0.50), 0.0)
	a._ball_glow(orb, Vector3.ZERO, Vector3(0.105, 0.115, 0.105), glow, 2.2)
	a._ball_glow(orb, Vector3(0.0, 0.10, 0.0), Vector3(0.07, 0.12, 0.07), glow_hi, 2.4)
	a._ball_glow(orb, Vector3(0.02, 0.22, 0.0), Vector3(0.035, 0.09, 0.035), glow_hi, 2.6)
	for i in 2:
		var sp := a._ball_glow(orb, Vector3(0.16 - 0.30 * float(i), 0.12 + 0.14 * float(i), 0.02), Vector3(0.035, 0.035, 0.035), glow_hi, 2.2)
		a._add_float(sp, 0.05, 1.6 + 0.3 * float(i), 0.0)
	a._add_float(orb, 0.06, 1.7, 0.0)
	# 右臂（-X）握法杖
	a._ball(g, Vector3(-0.36, 1.42, 0.02), Vector3(0.19, 0.17, 0.18), robe_hi, Vector3.ZERO, {"segs": 10})
	a._limb(g, Vector3(-0.38, 1.38, 0.04), Vector3(-0.50, 1.20, 0.16), 0.16, 0.18, robe, 8)
	a._limb(g, Vector3(-0.48, 1.22, 0.14), Vector3(-0.56, 1.12, 0.30), 0.22, 0.15, cloth, 9, {"ink": 0.55})
	a._ball(g, Vector3(-0.58, 1.14, 0.34), Vector3(0.085, 0.08, 0.09), skin, Vector3.ZERO, {"segs": 8})
	# 法杖（弯曲木杖 + 月牙 + 紫珠）
	var staff := a._grp(g, Vector3(-0.58, 0.0, 0.36), 0.0)
	staff.rotation.z = -0.04
	var wood: Color = Color(0.22, 0.15, 0.26)
	var prev := Vector3(0.0, 0.02, 0.0)
	var pts: Array = [Vector3(0.0, 0.02, 0.0), Vector3(0.05, 0.50, 0.0), Vector3(-0.04, 0.98, 0.0),
		Vector3(0.07, 1.42, 0.0), Vector3(0.0, 1.78, 0.0)]
	for i in range(1, pts.size()):
		var p: Vector3 = pts[i]
		a._limb(staff, prev, p, 0.055, 0.048, wood if i % 2 == 0 else wood.lightened(0.10), 7)
		prev = p
	a._limb(staff, Vector3(0.0, 1.78, 0.0), Vector3(-0.22, 1.98, 0.0), 0.065, 0.045, wood, 6)
	a._limb(staff, Vector3(-0.22, 1.98, 0.0), Vector3(-0.28, 2.24, 0.0), 0.045, 0.020, wood, 6)
	a._limb(staff, Vector3(0.0, 1.78, 0.0), Vector3(0.26, 2.02, 0.0), 0.055, 0.035, wood, 6)
	a._limb(staff, Vector3(0.26, 2.02, 0.0), Vector3(0.24, 2.28, 0.0), 0.035, 0.018, wood, 6)
	a._ball_glow(staff, Vector3(0.0, 2.04, 0.02), Vector3(0.155, 0.155, 0.155), glow, 2.2)
	a._torus(staff, Vector3(0.0, 2.04, 0.02), 0.18, 0.255, gold * 0.9, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 16, "ink": 0.4})
	for i in 2:
		var cr := a._grp(staff, Vector3(0.20, 1.78 - 0.24 * float(i), 0.08), 0.0)
		a._limb(cr, Vector3(0.0, 0.0, 0.0), Vector3(0.0, -0.20, 0.0), 0.015, 0.015, gold * 0.8, 5)
		a._cyl(cr, Vector3(0.0, -0.30, 0.0), 0.035, 0.05, 0.16, Color(0.62, 0.95, 0.62) if i == 0 else Color(0.90, 0.52, 0.92), Vector3.ZERO, 7, {"glow": 1.0, "ink": 0.3})
	# 头（尖下巴）
	a._cyl(g, Vector3(0.0, 1.58, 0.0), 0.085, 0.105, 0.14, skin_dk, Vector3.ZERO, 9)
	a._ball(g, Vector3(0.0, 1.72, 0.02), Vector3(0.185, 0.205, 0.175), skin, Vector3.ZERO, {"segs": 12})
	a._ball(g, Vector3(0.0, 1.61, 0.10), Vector3(0.10, 0.09, 0.09), skin, Vector3.ZERO, {"segs": 8})
	# 尖耳 + 耳坠
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.17, 1.74, 0.0), Vector3(sx * 0.30, 1.81, -0.04), 0.045, 0.015, skin, 6)
		a._ball(g, Vector3(sx * 0.19, 1.66, 0.04), Vector3(0.032, 0.05, 0.03), glow, Vector3.ZERO, {"glow": 1.4, "ink": 0.2, "segs": 7})
	# 紫眸 + 眼影 + 细眉
	for sx in [-1.0, 1.0]:
		a._ball(g, Vector3(sx * 0.085, 1.745, 0.165), Vector3(0.072, 0.045, 0.03), robe_dk, Vector3(0.0, 0.0, sx * 0.15), {"segs": 8, "ink": 0.2})
	_eyes(a, g, 1.735, 0.16, 0.082, 0.033, Color(0.62, 0.34, 0.95), 0.9)
	_brow(a, g, 1.795, 0.17, 0.085, 0.13, hair_dk, 0.16)
	a._ball(g, Vector3(0.0, 1.685, 0.185), Vector3(0.026, 0.04, 0.03), skin_dk, Vector3.ZERO, {"segs": 7})
	a._limb(g, Vector3(-0.05, 1.625, 0.17), Vector3(0.05, 1.625, 0.17), 0.022, 0.022, Color(0.46, 0.18, 0.44), 5, {"ink": 0.25})
	# 长银紫发
	a._ball(g, Vector3(0.0, 1.79, -0.03), Vector3(0.20, 0.15, 0.20), hair, Vector3.ZERO, {"segs": 12})
	for sx in [-1.0, 1.0]:
		a._limb(g, Vector3(sx * 0.16, 1.78, 0.06), Vector3(sx * 0.25, 1.48, 0.12), 0.060, 0.035, hair, 7)
		a._limb(g, Vector3(sx * 0.25, 1.48, 0.12), Vector3(sx * 0.28, 1.20, 0.08), 0.035, 0.015, hair_dk, 6)
		a._limb(g, Vector3(sx * 0.10, 1.88, -0.03), Vector3(sx * 0.26, 1.52, -0.18), 0.085, 0.045, hair_dk, 7)
		a._limb(g, Vector3(sx * 0.26, 1.52, -0.18), Vector3(sx * 0.30, 1.20, -0.20), 0.045, 0.015, hair_dk, 6)
	for i in 4:
		var x2: float = -0.13 + 0.085 * float(i)
		a._limb(g, Vector3(x2, 1.86, 0.10), Vector3(x2 * 1.25, 1.70, 0.19), 0.045, 0.020, hair, 6)
	# 尖顶女巫帽（大帽檐 + 弯折尖顶 + 金扣 + 星饰）
	a._cyl(g, Vector3(0.0, 1.905, -0.01), 0.52, 0.55, 0.055, robe_dk, Vector3(0.06, 0.0, -0.08), 18)
	a._cyl(g, Vector3(0.0, 1.885, -0.01), 0.52, 0.52, 0.035, robe_hi, Vector3(0.06, 0.0, -0.08), 18, {"ink": 0.4})
	# 帽筒（弯折两段）
	var hat := a._grp(g, Vector3(0.0, 1.94, -0.01), 0.0)
	hat.rotation.z = -0.10
	a._cyl(hat, Vector3(0.0, 0.17, 0.0), 0.235, 0.30, 0.34, robe, Vector3.ZERO, 12)
	a._cyl(hat, Vector3(0.0, 0.065, 0.0), 0.305, 0.305, 0.085, cloth, Vector3.ZERO, 12, {"ink": 0.45})
	a._box(hat, Vector3(0.0, 0.065, 0.295), Vector3(0.16, 0.15, 0.065), gold, Vector3.ZERO, {"ink": 0.35})
	a._box(hat, Vector3(0.0, 0.065, 0.325), Vector3(0.075, 0.085, 0.035), robe_dk, Vector3.ZERO, {"ink": 0.3})
	var hat_top := a._grp(hat, Vector3(0.0, 0.32, 0.0), 0.0)
	hat_top.rotation.z = 0.34
	a._cyl(hat_top, Vector3(0.0, 0.30, 0.0), 0.035, 0.235, 0.62, robe, Vector3.ZERO, 12)
	var tip := a._grp(hat_top, Vector3(0.0, 0.60, 0.0), 0.0)
	tip.rotation.z = 0.55
	a._cyl(tip, Vector3(0.0, 0.16, 0.0), 0.0, 0.04, 0.36, robe, Vector3.ZERO, 8)
	# 帽上星饰与补丁
	a._ball_glow(hat, Vector3(0.20, 0.22, 0.16), Vector3(0.055, 0.055, 0.04), gold, 0.9)
	a._box(hat, Vector3(-0.16, 0.22, 0.17), Vector3(0.15, 0.15, 0.035), robe_dk, Vector3(0.0, 0.0, 0.3), {"ink": 0.45})
	# 飘动布带
	a._limb(g, Vector3(-0.42, 1.84, -0.10), Vector3(-0.62, 1.62, -0.18), 0.035, 0.022, robe_dk, 5)
	a._limb(g, Vector3(-0.62, 1.62, -0.18), Vector3(-0.56, 1.38, -0.22), 0.022, 0.012, robe_dk, 5)
	# 周围飘浮光点
	for i in 4:
		var a3: float = float(i) * TAU / 4.0 + 0.5
		var sp2 := _ball_glow_c(a, Vector3(cos(a3) * 0.85, 0.8 + 0.36 * float(i), sin(a3) * 0.7), 0.05, glow_hi)
		g.add_child(sp2)
		a._add_float(sp2, 0.14, 0.9 + 0.15 * float(i), 0.0)
	a._omni(g, Vector3(0.35, 1.35, 0.95), glow, 1.5, 5.0)
	return g


# ================================================================ 守火人·灰烬

static func _keeper(a: HubArt) -> Node3D:
	var g := Node3D.new()
	var ash: Color = Color(0.25, 0.23, 0.25)
	var ash_hi: Color = Color(0.38, 0.35, 0.36)
	var charcoal: Color = Color(0.13, 0.12, 0.14)
	var charcoal_hi: Color = Color(0.20, 0.18, 0.21)
	var ember: Color = Color(1.0, 0.48, 0.16)
	var ember_hi: Color = Color(1.0, 0.72, 0.32)
	var leather: Color = Color(0.28, 0.20, 0.16)
	var gold: Color = Color(0.72, 0.50, 0.24)

	# 破旧长袍（直筒到地面，下摆撕裂）
	a._cyl(g, Vector3(0.0, 0.52, 0.0), 0.36, 0.56, 1.02, charcoal, Vector3.ZERO, 12)
	a._cyl(g, Vector3(0.0, 0.20, 0.0), 0.52, 0.60, 0.44, charcoal_hi, Vector3.ZERO, 12)
	for i in 8:
		var ang: float = float(i) * TAU / 8.0 + 0.2
		var h: float = 0.26 + 0.10 * sin(float(i) * 2.7)
		a._box(g, Vector3(cos(ang) * 0.55, 0.10 + h * 0.5, sin(ang) * 0.55), Vector3(0.22, h + 0.18, 0.07),
			charcoal if i % 2 == 0 else charcoal_hi, Vector3(0.0, -ang + PI * 0.5, 0.0), {"ink": 0.55})
	# 内袍火色前襟与焦痕裂纹
	a._box(g, Vector3(0.0, 0.78, 0.44), Vector3(0.22, 0.84, 0.07), Color(0.55, 0.22, 0.10), Vector3(-0.05, 0.0, 0.0), {"ink": 0.55})
	for i in 4:
		a._box(g, Vector3(-0.10 + 0.07 * float(i), 0.56 + 0.18 * float(i), 0.485), Vector3(0.045, 0.11, 0.025), ember,
			Vector3(0.0, 0.0, 0.4 - 0.3 * float(i % 2)), {"glow": 1.8, "ink": 0.12})
	# 腰带与余烬扣
	a._torus(g, Vector3(0.0, 0.98, 0.0), 0.33, 0.44, leather, Vector3.ZERO, Vector3(1.0, 0.55, 0.85), {"rings": 16})
	a._ball(g, Vector3(0.0, 0.98, 0.36), Vector3(0.10, 0.10, 0.07), ember, Vector3.ZERO, {"glow": 1.9, "ink": 0.15, "segs": 9})
	a._torus(g, Vector3(0.0, 0.98, 0.37), 0.095, 0.135, gold, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 12, "ink": 0.4})
	# 胸口余烬裂纹
	a._box(g, Vector3(0.0, 1.28, 0.345), Vector3(0.045, 0.24, 0.03), ember, Vector3(0.0, 0.0, 0.18), {"glow": 1.8, "ink": 0.1})
	a._box(g, Vector3(-0.12, 1.22, 0.335), Vector3(0.20, 0.04, 0.03), ember, Vector3(0.0, 0.0, -0.45), {"glow": 1.6, "ink": 0.1})
	a._box(g, Vector3(0.12, 1.36, 0.335), Vector3(0.18, 0.04, 0.03), ember, Vector3(0.0, 0.0, 0.5), {"glow": 1.6, "ink": 0.1})
	# 躯干与披肩
	a._ball(g, Vector3(0.0, 1.34, 0.0), Vector3(0.36, 0.36, 0.27), ash, Vector3.ZERO, {"segs": 12})
	a._ball(g, Vector3(0.0, 1.52, 0.0), Vector3(0.53, 0.20, 0.40), ash_hi, Vector3.ZERO, {"segs": 14})
	# 披肩破布条
	for i in 7:
		var a2: float = lerp(-1.20, 1.20, float(i) / 6.0) + PI
		var sx: float = sin(a2)
		var sz: float = cos(a2)
		a._limb(g, Vector3(sx * 0.48, 1.50, sz * 0.35), Vector3(sx * 0.56, 1.12 + 0.05 * float(i % 2), sz * 0.42), 0.08, 0.02, ash_hi if i % 2 == 0 else ash, 6, {"ink": 0.55})
	# 肩部兜帽披覆
	a._ball(g, Vector3(0.0, 1.56, -0.12), Vector3(0.36, 0.24, 0.30), charcoal, Vector3.ZERO, {"segs": 12})
	# 手臂
	# 右臂（-X）持火灯长杖
	a._ball(g, Vector3(-0.40, 1.46, 0.02), Vector3(0.19, 0.17, 0.18), ash, Vector3.ZERO, {"segs": 10})
	a._limb(g, Vector3(-0.42, 1.42, 0.04), Vector3(-0.56, 1.22, 0.16), 0.16, 0.19, charcoal, 8)
	a._limb(g, Vector3(-0.54, 1.24, 0.14), Vector3(-0.62, 1.12, 0.32), 0.24, 0.16, ash, 9, {"ink": 0.55})
	a._ball(g, Vector3(-0.64, 1.14, 0.38), Vector3(0.09, 0.085, 0.095), leather, Vector3.ZERO, {"segs": 8})
	# 长杖与吊灯
	var staff := a._grp(g, Vector3(-0.64, 0.0, 0.40), 0.0)
	staff.rotation.z = 0.03
	var wood: Color = Color(0.23, 0.16, 0.12)
	a._limb(staff, Vector3(0.0, 0.02, 0.0), Vector3(-0.04, 0.98, 0.0), 0.055, 0.050, wood, 7)
	a._limb(staff, Vector3(-0.04, 0.98, 0.0), Vector3(0.05, 1.88, 0.0), 0.050, 0.045, wood, 7)
	# 杖顶弯钩
	a._limb(staff, Vector3(0.05, 1.88, 0.0), Vector3(0.05, 2.08, 0.0), 0.045, 0.040, wood, 6)
	a._limb(staff, Vector3(0.05, 2.08, 0.0), Vector3(0.30, 2.16, 0.0), 0.040, 0.030, wood, 6)
	a._limb(staff, Vector3(0.30, 2.16, 0.0), Vector3(0.42, 2.04, 0.0), 0.030, 0.018, wood, 6)
	# 吊链与火笼灯
	a._limb(staff, Vector3(0.42, 2.04, 0.0), Vector3(0.42, 1.80, 0.0), 0.015, 0.015, Color(0.24, 0.22, 0.24), 5)
	_lantern(a, staff, Vector3(0.42, 1.52, 0.0))
	# 左臂（+X）托起一团余烬
	a._ball(g, Vector3(0.40, 1.46, 0.02), Vector3(0.19, 0.17, 0.18), ash, Vector3.ZERO, {"segs": 10})
	a._limb(g, Vector3(0.42, 1.42, 0.04), Vector3(0.56, 1.24, 0.16), 0.16, 0.19, charcoal, 8)
	a._limb(g, Vector3(0.54, 1.26, 0.14), Vector3(0.60, 1.14, 0.32), 0.23, 0.15, ash, 9, {"ink": 0.55})
	a._ball(g, Vector3(0.62, 1.14, 0.38), Vector3(0.09, 0.08, 0.10), leather, Vector3.ZERO, {"segs": 8})
	for i in 3:
		a._limb(g, Vector3(0.62 + 0.06 * float(i - 1), 1.14, 0.43), Vector3(0.62 + 0.075 * float(i - 1), 1.19, 0.49), 0.022, 0.014, leather, 5)
	var ember_orb := a._grp(g, Vector3(0.63, 1.34, 0.52), 0.0)
	a._ball_glow(ember_orb, Vector3.ZERO, Vector3(0.095, 0.105, 0.095), ember, 2.2)
	a._ball_glow(ember_orb, Vector3(0.0, 0.10, 0.0), Vector3(0.06, 0.11, 0.06), ember_hi, 2.4)
	a._ball_glow(ember_orb, Vector3(0.02, 0.22, 0.0), Vector3(0.028, 0.08, 0.028), ember_hi, 2.6)
	a._add_float(ember_orb, 0.05, 1.7, 0.0)
	# 兜帽（大兜帽内部漆黑，只露两点余烬眼）
	a._cyl(g, Vector3(0.0, 1.58, 0.0), 0.16, 0.22, 0.16, ash_hi, Vector3.ZERO, 10)
	a._ball(g, Vector3(0.0, 1.76, 0.0), Vector3(0.285, 0.32, 0.275), charcoal, Vector3.ZERO, {"segs": 14})
	# 兜帽开口（前侧深洞）
	a._ball(g, Vector3(0.0, 1.75, 0.19), Vector3(0.20, 0.235, 0.14), Color(0.035, 0.030, 0.035), Vector3.ZERO, {"segs": 12, "ink": 0.7, "shade": 0.35})
	# 兜帽尖（向后垂）
	a._limb(g, Vector3(0.0, 2.02, -0.06), Vector3(-0.06, 2.10, -0.28), 0.16, 0.10, charcoal, 8)
	a._limb(g, Vector3(-0.06, 2.10, -0.28), Vector3(-0.16, 2.00, -0.44), 0.10, 0.025, charcoal_hi, 7)
	# 兜帽边缘火纹
	a._torus(g, Vector3(0.0, 1.75, 0.21), 0.215, 0.255, charcoal_hi, Vector3(1.42, 0.0, 0.0), Vector3(1.0, 1.18, 1.0), {"rings": 18, "ring_segs": 6, "ink": 0.55})
	# 余烬双眼
	for sx in [-1.0, 1.0]:
		a._ball_glow(g, Vector3(sx * 0.085, 1.775, 0.30), Vector3(0.040, 0.026, 0.025), ember_hi, 2.6)
		a._ball_glow(g, Vector3(sx * 0.085, 1.775, 0.315), Vector3(0.020, 0.016, 0.015), Color(1.0, 0.92, 0.68), 2.8)
	# 兜帽上的余烬王冠（四枚尖刺）
	for i in 4:
		var cx: float = -0.15 + 0.10 * float(i)
		var ch: float = 0.14 + 0.08 * float((i + 1) % 2)
		a._cone(g, Vector3(cx, 2.05 + ch * 0.4, 0.04), 0.035, ch, charcoal_hi, Vector3(0.0, 0.0, (float(i) - 1.5) * -0.14), 5)
		a._ball_glow(g, Vector3(cx, 2.05 + ch * 0.92, 0.04), Vector3(0.028, 0.035, 0.028), ember, 2.4)
	# 飘散余烬
	for i in 3:
		var sp := _ball_glow_c(a, Vector3(0.20 * sin(float(i) * 2.4), 1.70 + 0.18 * float(i), 0.34), 0.038, ember_hi)
		g.add_child(sp)
		a._add_float(sp, 0.07, 1.8 + 0.2 * float(i), 0.0)
	a._omni(g, Vector3(0.25, 1.45, 0.95), ember, 1.7, 5.5)
	return g


static func _lantern(a: HubArt, parent: Node3D, pos: Vector3) -> void:
	var g := a._grp(parent, pos, 0.0)
	var metal: Color = Color(0.26, 0.22, 0.20)
	a._cyl(g, Vector3(0.0, 0.22, 0.0), 0.05, 0.12, 0.14, metal, Vector3.ZERO, 8)
	a._cyl(g, Vector3(0.0, -0.22, 0.0), 0.12, 0.06, 0.14, metal, Vector3.ZERO, 8)
	for i in 4:
		var ang: float = float(i) * TAU / 4.0 + PI * 0.25
		a._limb(g, Vector3(cos(ang) * 0.105, 0.16, sin(ang) * 0.105), Vector3(cos(ang) * 0.105, -0.16, sin(ang) * 0.105), 0.022, 0.022, metal, 5)
	a._ball_glow(g, Vector3(0.0, 0.0, 0.0), Vector3(0.11, 0.15, 0.11), Color(1.0, 0.48, 0.16), 2.2)
	a._ball_glow(g, Vector3(0.0, 0.03, 0.0), Vector3(0.055, 0.09, 0.055), Color(1.0, 0.85, 0.48), 2.6)
	a._add_float(g, 0.035, 1.5, 0.0)
	a._omni(g, Vector3(0.0, 0.0, 0.25), Color(1.0, 0.48, 0.16), 1.3, 4.5)