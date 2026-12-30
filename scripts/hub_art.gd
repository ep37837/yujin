class_name HubArt
extends Node3D
## 局外营地 3D 建模：5 大层主题场景（王都广场 / 精灵林地 / 矮人熔炉大厅 / 女巫谷 / 魔王城）
## + 3D 远征之门 / 传送石碑 / 武器祭坛 + 浮动光效动画。
## 所有部件用程序化网格 + enemy_model.gdshader（手绘墨线两阶明暗）拼装，地面复用 paving.gdshader。
## 色板与局内外风格一致：王都冷灰蓝+旧木，精灵苔绿，矮人暖砂岩+炉火，女巫紫灰，魔王暗红黑曜。

const MODEL_SHADER := preload("res://assets/shaders/enemy_model.gdshader")
const PAVING_SHADER := preload("res://assets/shaders/paving.gdshader")

# ---------------------------------------------------------------- 调色板
const PALETTES: Array = [
	{ # 0 王都
		"stone": Color(0.45, 0.47, 0.56), "stone_hi": Color(0.64, 0.66, 0.75), "stone_dk": Color(0.23, 0.25, 0.34),
		"wood": Color(0.36, 0.24, 0.15), "wood_hi": Color(0.53, 0.37, 0.22), "wood_dk": Color(0.18, 0.115, 0.075),
		"plaster": Color(0.68, 0.60, 0.47), "roof": Color(0.48, 0.21, 0.16), "roof_b": Color(0.30, 0.35, 0.44),
		"cloth": Color(0.50, 0.09, 0.10), "cloth_hi": Color(0.72, 0.20, 0.18), "accent": Color(0.15, 0.25, 0.55),
		"gold": Color(0.78, 0.58, 0.24), "glow": Color(1.0, 0.72, 0.32), "dark": Color(0.075, 0.085, 0.125),
		"leaf": Color(0.28, 0.40, 0.20), "leaf_hi": Color(0.42, 0.55, 0.26),
		"iron": Color(0.29, 0.31, 0.38), "iron_hi": Color(0.50, 0.53, 0.60),
		"sky": Color(0.035, 0.050, 0.085), "ambient": Color(0.58, 0.63, 0.80), "amb_e": 0.54,
		"sun_col": Color(1.0, 0.94, 0.86), "sun_e": 1.06,
	},
	{ # 1 精灵之森
		"stone": Color(0.42, 0.52, 0.38), "stone_hi": Color(0.58, 0.69, 0.49), "stone_dk": Color(0.20, 0.29, 0.20),
		"wood": Color(0.30, 0.21, 0.13), "wood_hi": Color(0.42, 0.31, 0.18), "wood_dk": Color(0.15, 0.10, 0.06),
		"plaster": Color(0.55, 0.61, 0.42), "roof": Color(0.18, 0.31, 0.15), "roof_b": Color(0.24, 0.39, 0.19),
		"cloth": Color(0.17, 0.36, 0.19), "cloth_hi": Color(0.32, 0.56, 0.27), "accent": Color(0.45, 0.72, 0.33),
		"gold": Color(0.70, 0.60, 0.25), "glow": Color(0.55, 0.92, 0.42), "dark": Color(0.050, 0.075, 0.055),
		"leaf": Color(0.15, 0.31, 0.11), "leaf_hi": Color(0.29, 0.47, 0.16),
		"iron": Color(0.27, 0.33, 0.28), "iron_hi": Color(0.45, 0.52, 0.44),
		"sky": Color(0.025, 0.060, 0.045), "ambient": Color(0.44, 0.60, 0.48), "amb_e": 0.56,
		"sun_col": Color(0.90, 0.98, 0.82), "sun_e": 1.10,
	},
	{ # 2 矮人国
		"stone": Color(0.58, 0.47, 0.35), "stone_hi": Color(0.76, 0.63, 0.47), "stone_dk": Color(0.31, 0.24, 0.17),
		"wood": Color(0.34, 0.23, 0.13), "wood_hi": Color(0.49, 0.33, 0.19), "wood_dk": Color(0.17, 0.11, 0.07),
		"plaster": Color(0.64, 0.52, 0.38), "roof": Color(0.28, 0.24, 0.22), "roof_b": Color(0.35, 0.29, 0.24),
		"cloth": Color(0.55, 0.18, 0.10), "cloth_hi": Color(0.78, 0.32, 0.16), "accent": Color(0.92, 0.48, 0.16),
		"gold": Color(0.86, 0.62, 0.22), "glow": Color(1.0, 0.56, 0.20), "dark": Color(0.070, 0.055, 0.045),
		"leaf": Color(0.32, 0.38, 0.21), "leaf_hi": Color(0.44, 0.50, 0.26),
		"iron": Color(0.35, 0.29, 0.23), "iron_hi": Color(0.58, 0.47, 0.34),
		"sky": Color(0.060, 0.042, 0.032), "ambient": Color(0.64, 0.53, 0.43), "amb_e": 0.50,
		"sun_col": Color(1.0, 0.87, 0.68), "sun_e": 1.04,
	},
	{ # 3 女巫谷
		"stone": Color(0.47, 0.41, 0.61), "stone_hi": Color(0.66, 0.58, 0.82), "stone_dk": Color(0.25, 0.20, 0.35),
		"wood": Color(0.26, 0.19, 0.25), "wood_hi": Color(0.40, 0.30, 0.38), "wood_dk": Color(0.13, 0.09, 0.14),
		"plaster": Color(0.48, 0.42, 0.54), "roof": Color(0.22, 0.14, 0.33), "roof_b": Color(0.33, 0.20, 0.43),
		"cloth": Color(0.31, 0.16, 0.47), "cloth_hi": Color(0.52, 0.28, 0.72), "accent": Color(0.86, 0.40, 0.95),
		"gold": Color(0.78, 0.56, 0.90), "glow": Color(0.78, 0.44, 1.0), "dark": Color(0.060, 0.045, 0.090),
		"leaf": Color(0.23, 0.36, 0.27), "leaf_hi": Color(0.38, 0.55, 0.34),
		"iron": Color(0.30, 0.26, 0.38), "iron_hi": Color(0.50, 0.44, 0.64),
		"sky": Color(0.040, 0.030, 0.075), "ambient": Color(0.60, 0.52, 0.80), "amb_e": 0.62,
		"sun_col": Color(0.90, 0.82, 1.0), "sun_e": 1.12,
	},
	{ # 4 魔王城
		"stone": Color(0.38, 0.30, 0.32), "stone_hi": Color(0.57, 0.45, 0.45), "stone_dk": Color(0.19, 0.14, 0.16),
		"wood": Color(0.23, 0.13, 0.11), "wood_hi": Color(0.36, 0.21, 0.17), "wood_dk": Color(0.10, 0.06, 0.055),
		"plaster": Color(0.33, 0.24, 0.24), "roof": Color(0.21, 0.11, 0.13), "roof_b": Color(0.29, 0.13, 0.13),
		"cloth": Color(0.38, 0.055, 0.065), "cloth_hi": Color(0.62, 0.115, 0.095), "accent": Color(0.86, 0.22, 0.16),
		"gold": Color(0.75, 0.46, 0.20), "glow": Color(1.0, 0.40, 0.15), "dark": Color(0.050, 0.035, 0.040),
		"leaf": Color(0.22, 0.16, 0.16), "leaf_hi": Color(0.32, 0.22, 0.21),
		"iron": Color(0.25, 0.20, 0.21), "iron_hi": Color(0.44, 0.34, 0.34),
		"sky": Color(0.055, 0.020, 0.025), "ambient": Color(0.62, 0.44, 0.46), "amb_e": 0.54,
		"sun_col": Color(1.0, 0.74, 0.62), "sun_e": 1.16,
	},
]

const PAVING_PALETTES: Array = [
	{"base": Color(0.25, 0.255, 0.295), "stone_b": Color(0.31, 0.305, 0.33), "grout": Color(0.030, 0.033, 0.048),
		"moss": 0.05, "moss_color": Color(0.20, 0.30, 0.20), "ember": 0.0, "ember_color": Color(1.0, 0.45, 0.16)},
	{"base": Color(0.19, 0.27, 0.15), "stone_b": Color(0.24, 0.25, 0.19), "grout": Color(0.020, 0.032, 0.022),
		"moss": 0.52, "moss_color": Color(0.19, 0.32, 0.15), "ember": 0.0, "ember_color": Color(1.0, 0.45, 0.16)},
	{"base": Color(0.38, 0.31, 0.24), "stone_b": Color(0.45, 0.38, 0.29), "grout": Color(0.055, 0.038, 0.028),
		"moss": 0.0, "moss_color": Color(0.22, 0.34, 0.24), "ember": 0.08, "ember_color": Color(1.0, 0.45, 0.16)},
	{"base": Color(0.32, 0.30, 0.40), "stone_b": Color(0.40, 0.37, 0.42), "grout": Color(0.038, 0.028, 0.060),
		"moss": 0.12, "moss_color": Color(0.22, 0.34, 0.24), "ember": 0.12, "ember_color": Color(0.70, 0.42, 1.0)},
	{"base": Color(0.31, 0.255, 0.245), "stone_b": Color(0.38, 0.30, 0.27), "grout": Color(0.030, 0.018, 0.022),
		"moss": 0.0, "moss_color": Color(0.22, 0.34, 0.24), "ember": 0.34, "ember_color": Color(1.0, 0.34, 0.12)},
]

var theme_idx: int = 0
var _pal: Dictionary = {}
var _pav: Dictionary = {}
var _mats: Dictionary = {}
var _floaters: Array = []
var _lights: Array = []
var _flames: Array = []
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0


func _ready() -> void:
	set_process(true)


func set_theme(idx: int) -> void:
	theme_idx = clampi(idx, 0, PALETTES.size() - 1)
	_pal = PALETTES[theme_idx]
	_pav = PAVING_PALETTES[theme_idx]
	_mats.clear()
	_floaters.clear()
	_lights.clear()
	_flames.clear()
	_rng.seed = 20261230 + theme_idx * 977


func _process(delta: float) -> void:
	_t += delta
	for f in _floaters:
		var n = f["n"]
		if n == null or not is_instance_valid(n):
			continue
		n.position.y = f["y0"] + sin(_t * float(f["speed"]) + float(f["phase"])) * float(f["amp"])
		if float(f["spin"]) != 0.0:
			n.rotation.y += float(f["spin"]) * delta
	for l in _lights:
		var ln = l["l"]
		if ln == null or not is_instance_valid(ln):
			continue
		ln.light_energy = float(l["e"]) * (0.9 + 0.1 * sin(_t * 5.5 + float(l["ph"])))
	for fm in _flames:
		var fn = fm["n"]
		if fn == null or not is_instance_valid(fn):
			continue
		var s: float = 0.92 + 0.10 * sin(_t * 11.0 + float(fm["ph"])) + 0.04 * sin(_t * 23.0 + float(fm["ph"]) * 2.1)
		fn.scale = Vector3(s, s * (1.0 + 0.08 * sin(_t * 8.0 + float(fm["ph"]))), s)


# ================================================================ 基础工具

func _p(key: String) -> Color:
	return _pal.get(key, Color(0.5, 0.5, 0.5))


func _mat(col: Color, opts: Dictionary = {}) -> ShaderMaterial:
	var ink: float = float(opts.get("ink", 0.72))
	var shade: float = float(opts.get("shade", 0.66))
	# 兼容渲染器下自发光会直接叠加在受光色上，稍高就过曝成白块；统一压到不会发白的强度
	var glow: float = clampf(float(opts.get("glow", 0.0)) * 0.30, 0.0, 0.78)
	var key: String = "%s|%.2f|%.2f|%.2f" % [col.to_html(false), ink, shade, glow]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = MODEL_SHADER
	m.set_shader_parameter("base_color", col)
	m.set_shader_parameter("tint", Color.WHITE)
	m.set_shader_parameter("state_color", Color.WHITE)
	m.set_shader_parameter("use_texture", false)
	m.set_shader_parameter("ink", ink)
	m.set_shader_parameter("shade_floor", shade)
	m.set_shader_parameter("glow", glow)
	_mats[key] = m
	return m


func _glow_mat(col: Color, glow: float = 1.6) -> ShaderMaterial:
	return _mat(col, {"ink": 0.15, "shade": 0.90, "glow": glow})


func _grp(parent: Node3D, pos: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = yaw
	parent.add_child(n)
	return n


func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.rotation = rot
	n.scale = scl
	parent.add_child(n)
	return n


func _box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, opts: Dictionary = {}) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _mi(parent, bm, _mat(col, opts), pos, rot)


func _ball(parent: Node3D, pos: Vector3, radii: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, opts: Dictionary = {}) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = int(opts.get("segs", 12))
	sm.rings = 6
	return _mi(parent, sm, _mat(col, opts), pos, rot, radii)


func _ball_glow(parent: Node3D, pos: Vector3, radii: Vector3, col: Color, glow: float = 1.5) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 10
	sm.rings = 5
	return _mi(parent, sm, _glow_mat(col, glow), pos, Vector3.ZERO, radii)


func _cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, col: Color, rot: Vector3 = Vector3.ZERO, segs: int = 10, opts: Dictionary = {}) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	return _mi(parent, cm, _mat(col, opts), pos, rot)


func _cone(parent: Node3D, pos: Vector3, r: float, h: float, col: Color, rot: Vector3 = Vector3.ZERO, segs: int = 8, opts: Dictionary = {}) -> MeshInstance3D:
	return _cyl(parent, pos, 0.0, r, h, col, rot, segs, opts)


func _prism(parent: Node3D, pos: Vector3, size: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, opts: Dictionary = {}) -> MeshInstance3D:
	var pm := PrismMesh.new()
	pm.size = size
	pm.left_to_right = 0.5
	return _mi(parent, pm, _mat(col, opts), pos, rot)


func _torus(parent: Node3D, pos: Vector3, inner: float, outer: float, col: Color, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, opts: Dictionary = {}) -> MeshInstance3D:
	var tm := TorusMesh.new()
	tm.inner_radius = inner
	tm.outer_radius = outer
	tm.rings = int(opts.get("rings", 20))
	tm.ring_segments = int(opts.get("ring_segs", 8))
	return _mi(parent, tm, _mat(col, opts), pos, rot, scl)


func _limb(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, segs: int = 8, opts: Dictionary = {}) -> MeshInstance3D:
	var d: Vector3 = b - a
	var ln: float = maxf(d.length(), 0.001)
	var cm := CylinderMesh.new()
	cm.top_radius = r1
	cm.bottom_radius = r0
	cm.height = ln
	cm.radial_segments = segs
	cm.rings = 1
	var mid: Vector3 = (a + b) * 0.5
	var q := Quaternion(Vector3.UP, d.normalized())
	var n := MeshInstance3D.new()
	n.mesh = cm
	n.material_override = _mat(col, opts)
	n.position = mid
	n.basis = Basis(q)
	parent.add_child(n)
	return n


func _limb_glow(parent: Node3D, a: Vector3, b: Vector3, r0: float, r1: float, col: Color, glow: float = 1.5) -> MeshInstance3D:
	return _limb(parent, a, b, r0, r1, col, 6, {"glow": glow, "ink": 0.15, "shade": 0.9})


func _quad(parent: Node3D, pos: Vector3, size: Vector2, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = size
	return _mi(parent, qm, mat, pos, rot)


func _add_float(node: Node3D, amp: float = 0.07, speed: float = 1.4, spin: float = 0.0) -> void:
	_floaters.append({"n": node, "y0": node.position.y, "amp": amp, "speed": speed, "spin": spin, "phase": _rng.randf() * TAU})


func _omni(parent: Node3D, pos: Vector3, col: Color, energy: float, range_m: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	var e: float = energy * 0.32
	l.position = pos
	l.light_color = col
	l.light_energy = e
	l.omni_range = range_m * 0.95
	l.omni_attenuation = 1.5
	l.shadow_enabled = false
	parent.add_child(l)
	_lights.append({"l": l, "e": e, "ph": _rng.randf() * TAU})
	return l


func _flame(parent: Node3D, pos: Vector3, s: float, col: Color) -> Node3D:
	var g := _grp(parent, pos, 0.0)
	_ball_glow(g, Vector3(0.0, 0.12 * s, 0.0), Vector3(0.24, 0.30, 0.24) * s, col, 2.2)
	_ball_glow(g, Vector3(0.0, 0.30 * s, 0.0), Vector3(0.15, 0.26, 0.15) * s, col.lerp(Color.WHITE, 0.35), 2.4)
	_cone(g, Vector3(0.0, 0.46 * s, 0.0), 0.10 * s, 0.34 * s, col.lerp(Color(1.0, 0.92, 0.6), 0.4), Vector3.ZERO, 6, {"glow": 2.6, "ink": 0.05, "shade": 1.0})
	_flames.append({"n": g, "ph": _rng.randf() * TAU})
	return g


func _apply_env(env: Environment, sun: DirectionalLight3D) -> void:
	env.background_color = _p("sky")
	env.ambient_light_color = _p("ambient")
	env.ambient_light_energy = float(_pal["amb_e"])
	sun.light_color = _p("sun_col")
	sun.light_energy = float(_pal["sun_e"])


# ================================================================ 通用地面

func _build_floor() -> void:
	# 地面：程序化石板 + 中央拼花 + 压边石框
	var pm := PlaneMesh.new()
	pm.size = Vector2(28.6, 15.8)
	var mat := ShaderMaterial.new()
	mat.shader = PAVING_SHADER
	for k in ["base", "stone_b", "grout", "moss_color", "ember_color"]:
		var key: String = {"base": "stone_color", "stone_b": "stone_color_b", "grout": "grout_color",
			"moss_color": "moss_color", "ember_color": "ember_color"}[k]
		mat.set_shader_parameter(key, _pav[k])
	mat.set_shader_parameter("stone_size", 0.90)
	mat.set_shader_parameter("grout", 0.026)
	mat.set_shader_parameter("moss", float(_pav["moss"]))
	mat.set_shader_parameter("ember", float(_pav["ember"]))
	mat.set_shader_parameter("brightness", 1.0)
	mat.set_shader_parameter("shade_floor", 0.64)
	var floor_mi := _mi(self, pm, mat, Vector3(0.0, 0.0, 0.0))
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 中央小石板拼花
	var im := PlaneMesh.new()
	im.size = Vector2(13.6, 8.4)
	var inlay := ShaderMaterial.new()
	inlay.shader = PAVING_SHADER
	for k in ["base", "stone_b", "grout", "moss_color", "ember_color"]:
		var key2: String = {"base": "stone_color", "stone_b": "stone_color_b", "grout": "grout_color",
			"moss_color": "moss_color", "ember_color": "ember_color"}[k]
		inlay.set_shader_parameter(key2, _pav[k])
	inlay.set_shader_parameter("stone_size", 0.54)
	inlay.set_shader_parameter("grout", 0.022)
	inlay.set_shader_parameter("moss", float(_pav["moss"]))
	inlay.set_shader_parameter("ember", float(_pav["ember"]))
	inlay.set_shader_parameter("brightness", 1.05)
	inlay.set_shader_parameter("shade_floor", 0.64)
	var inlay_mi := _mi(self, im, inlay, Vector3(0.0, 0.008, 0.9))
	inlay_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 石框压边
	var fc: Color = _p("stone") * 0.62
	var cx: float = 0.0
	var cz: float = 0.9
	var hw: float = 6.8
	var hd: float = 4.2
	var t: float = 0.16
	_box(self, Vector3(cx, 0.022, cz - hd - t * 0.5), Vector3(hw * 2.0 + t * 2.0, 0.036, t), fc, Vector3.ZERO, {"ink": 0.5})
	_box(self, Vector3(cx, 0.022, cz + hd + t * 0.5), Vector3(hw * 2.0 + t * 2.0, 0.036, t), fc, Vector3.ZERO, {"ink": 0.5})
	_box(self, Vector3(cx - hw - t * 0.5, 0.022, cz), Vector3(t, 0.036, hd * 2.0), fc, Vector3.ZERO, {"ink": 0.5})
	_box(self, Vector3(cx + hw + t * 0.5, 0.022, cz), Vector3(t, 0.036, hd * 2.0), fc, Vector3.ZERO, {"ink": 0.5})
	# 四角菱形饰石
	var gc: Color = _p("gold") * 0.72
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(self, Vector3(sx * (hw - 0.35), 0.030, cz + sz * (hd - 0.35)), Vector3(0.42, 0.03, 0.42), gc,
				Vector3(0.0, PI * 0.25, 0.0), {"ink": 0.55})

	# 外沿石台边界（挡住地面边缘）
	_build_curbs()
	# 场景外围大地面
	var outer := PlaneMesh.new()
	outer.size = Vector2(90.0, 70.0)
	var om := StandardMaterial3D.new()
	om.albedo_color = _p("sky").lerp(_p("stone_dk"), 0.35)
	om.roughness = 1.0
	_mi(self, outer, om, Vector3(0.0, -0.14, 0.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_curbs() -> void:
	var c: Color = _p("stone") * 0.60
	var hi: Color = _p("stone_hi") * 0.55
	# 左右矮石栏
	for side in [-1.0, 1.0]:
		_box(self, Vector3(side * 14.25, 0.24, 0.0), Vector3(0.36, 0.48, 15.7), c, Vector3.ZERO, {"ink": 0.7})
		_box(self, Vector3(side * 14.25, 0.50, 0.0), Vector3(0.52, 0.10, 15.9), hi, Vector3.ZERO, {"ink": 0.5})
		# 栏柱
		for z in [-7.2, -3.6, 0.0, 3.6, 7.2]:
			_box(self, Vector3(side * 14.25, 0.64, z), Vector3(0.62, 0.86, 0.62), c, Vector3.ZERO, {"ink": 0.75})
			_box(self, Vector3(side * 14.25, 1.12, z), Vector3(0.74, 0.12, 0.74), hi, Vector3.ZERO, {"ink": 0.5})
	# 南侧矮石台（前景收边）
	_box(self, Vector3(0.0, 0.20, 8.0), Vector3(28.9, 0.40, 0.42), c, Vector3.ZERO, {"ink": 0.7})
	_box(self, Vector3(0.0, 0.44, 8.0), Vector3(29.1, 0.10, 0.56), hi, Vector3.ZERO, {"ink": 0.5})


func build_environment() -> void:
	_build_floor()
	match theme_idx:
		0: _build_kingdom()
		1: _build_elf()
		2: _build_dwarf()
		3: _build_witch()
		_: _build_demon()


# ================================================================ 通用小件

func _barrel(parent: Node3D, pos: Vector3, s: float = 1.0, col: Color = Color(0.36, 0.24, 0.14), band_col: Color = Color(0.26, 0.28, 0.34)) -> void:
	var g := _grp(parent, pos, _rng.randf() * 0.6)
	_cyl(g, Vector3(0.0, 0.42 * s, 0.0), 0.34 * s, 0.30 * s, 0.84 * s, col, Vector3.ZERO, 10)
	_cyl(g, Vector3(0.0, 0.86 * s, 0.0), 0.33 * s, 0.33 * s, 0.05 * s, col.lightened(0.12), Vector3.ZERO, 10)
	for y in [0.18, 0.46, 0.72]:
		_cyl(g, Vector3(0.0, y * s, 0.0), 0.355 * s, 0.355 * s, 0.055 * s, band_col, Vector3.ZERO, 10, {"ink": 0.5})


func _crate(parent: Node3D, pos: Vector3, s: float = 1.0, yaw: float = 0.0, col: Color = Color(0.38, 0.26, 0.15)) -> void:
	var g := _grp(parent, pos, yaw)
	_box(g, Vector3(0.0, 0.34 * s, 0.0), Vector3(0.68, 0.66, 0.68) * s, col)
	_box(g, Vector3(0.0, 0.70 * s, 0.0), Vector3(0.76, 0.07, 0.76) * s, col.lightened(0.10), Vector3.ZERO, {"ink": 0.55})
	_box(g, Vector3(0.0, 0.34 * s, 0.0), Vector3(0.72, 0.09, 0.72) * s, col.darkened(0.22), Vector3.ZERO, {"ink": 0.45})
	for sx in [-1.0, 1.0]:
		_box(g, Vector3(sx * 0.33 * s, 0.34 * s, 0.0), Vector3(0.07, 0.70, 0.72) * s, col.darkened(0.18), Vector3.ZERO, {"ink": 0.45})


func _sack(parent: Node3D, pos: Vector3, s: float = 1.0, col: Color = Color(0.62, 0.52, 0.36)) -> void:
	_ball(parent, pos + Vector3(0.0, 0.24 * s, 0.0), Vector3(0.30, 0.28, 0.28) * s, col)
	_cyl(parent, pos + Vector3(0.0, 0.47 * s, 0.0), 0.10 * s, 0.15 * s, 0.14 * s, col.darkened(0.12), Vector3.ZERO, 7)
	_box(parent, pos + Vector3(0.0, 0.46 * s, 0.0), Vector3(0.25 * s, 0.04 * s, 0.04 * s), col.darkened(0.35), Vector3.ZERO, {"ink": 0.4})


func _torch_post(parent: Node3D, pos: Vector3, col_wood: Color, col_iron: Color, col_glow: Color, s: float = 1.0) -> void:
	var g := _grp(parent, pos, 0.0)
	_box(g, Vector3(0.0, 0.12 * s, 0.0), Vector3(0.42, 0.24, 0.42) * s, _p("stone") * 0.72)
	_cyl(g, Vector3(0.0, 1.15 * s, 0.0), 0.09 * s, 0.12 * s, 2.0 * s, col_wood, Vector3.ZERO, 8)
	_box(g, Vector3(0.0, 1.34 * s, 0.0), Vector3(0.28, 0.07, 0.28) * s, col_iron, Vector3.ZERO, {"ink": 0.5})
	_cyl(g, Vector3(0.0, 1.50 * s, 0.0), 0.17 * s, 0.13 * s, 0.28 * s, col_iron, Vector3.ZERO, 8)
	_flame(g, Vector3(0.0, 1.68 * s, 0.0), 0.85 * s, col_glow)
	_omni(g, Vector3(0.0, 1.85 * s, 0.0), col_glow, 1.5, 6.5)


func _rope_flags(parent: Node3D, a: Vector3, b: Vector3, sag: float, cols: Array, count: int = 7, flag_w: float = 0.34) -> void:
	var prev: Vector3 = a
	var rope_col: Color = Color(0.28, 0.22, 0.16)
	for i in range(1, count + 1):
		var t: float = float(i) / float(count)
		var p: Vector3 = a.lerp(b, t)
		p.y -= sin(t * PI) * sag
		_limb(parent, prev, p, 0.022, 0.022, rope_col, 5, {"ink": 0.4})
		if i < count:
			var c: Color = cols[(i - 1) % cols.size()]
			var g := _grp(parent, p + Vector3(0.0, -flag_w * 0.45, 0.0), 0.0)
			_prism(g, Vector3.ZERO, Vector3(flag_w, flag_w * 0.95, 0.035), c, Vector3(0.0, 0.0, PI))
		prev = p


func _fire_bowl(parent: Node3D, pos: Vector3, col_bowl: Color, col_glow: Color, s: float = 1.0, with_light: bool = true) -> void:
	var g := _grp(parent, pos, 0.0)
	_cyl(g, Vector3(0.0, 0.52 * s, 0.0), 0.30 * s, 0.42 * s, 0.46 * s, col_bowl, Vector3.ZERO, 10)
	_cyl(g, Vector3(0.0, 0.78 * s, 0.0), 0.48 * s, 0.34 * s, 0.18 * s, col_bowl * 0.86, Vector3.ZERO, 10)
	for a in 3:
		var ang: float = float(a) * TAU / 3.0 + 0.5
		_limb(g, Vector3(cos(ang) * 0.34 * s, 0.26 * s, sin(ang) * 0.34 * s), Vector3(cos(ang) * 0.16 * s, 0.02, sin(ang) * 0.16 * s), 0.05 * s, 0.05 * s, col_bowl * 0.76, 5)
	_flame(g, Vector3(0.0, 0.84 * s, 0.0), 1.0 * s, col_glow)
	if with_light:
		_omni(g, Vector3(0.0, 1.15 * s, 0.0), col_glow, 1.7, 6.5)


func _banner(parent: Node3D, pos: Vector3, yaw: float, w: float, h: float, col: Color, trim: Color, long_tail: bool = true) -> Node3D:
	var g := _grp(parent, pos, yaw)
	_limb(g, Vector3(-w * 0.55, 0.0, 0.0), Vector3(w * 0.55, 0.0, 0.0), 0.035, 0.035, _p("wood_dk"), 6)
	_ball(g, Vector3(-w * 0.58, 0.0, 0.0), Vector3(0.065, 0.065, 0.065), _p("gold"))
	_ball(g, Vector3(w * 0.58, 0.0, 0.0), Vector3(0.065, 0.065, 0.065), _p("gold"))
	_box(g, Vector3(0.0, -h * 0.5, 0.0), Vector3(w, h, 0.035), col)
	_box(g, Vector3(0.0, -h + 0.06, 0.0), Vector3(w + 0.03, 0.09, 0.055), trim, Vector3.ZERO, {"ink": 0.5})
	if long_tail:
		_prism(g, Vector3(0.0, -h - 0.20, 0.0), Vector3(w * 0.72, 0.42, 0.035), col, Vector3(0.0, 0.0, PI))
	# 纹章
	if trim != Color.BLACK:
		_box(g, Vector3(0.0, -h * 0.46, 0.03), Vector3(w * 0.34, w * 0.34, 0.03), trim, Vector3(0.0, 0.0, PI * 0.25), {"ink": 0.4})
		_ball(g, Vector3(0.0, -h * 0.46, 0.05), Vector3(w * 0.08, w * 0.08, 0.04), _p("gold"))
	return g


# ================================================================ 0 王都广场

func _build_kingdom() -> void:
	var stone: Color = _p("stone")
	var hi: Color = _p("stone_hi")
	var dk: Color = _p("stone_dk")
	# 北侧城墙（中段留出城门/传送门位置）
	for side in [-1.0, 1.0]:
		_box(self, Vector3(side * 9.6, 1.65, -9.1), Vector3(8.8, 3.3, 0.95), stone * 0.78)
		_box(self, Vector3(side * 9.6, 0.42, -9.1), Vector3(9.0, 0.84, 1.15), dk * 1.05)
		_box(self, Vector3(side * 9.6, 3.38, -9.1), Vector3(9.0, 0.18, 1.12), hi * 0.80)
		for i in 6:
			_box(self, Vector3(side * (5.7 + float(i) * 1.52), 3.68, -9.1), Vector3(0.78, 0.50, 0.95), stone * 0.86)
	# 城墙门楼（两侧圆塔，前移到可视范围内以完整露出锥顶）
	for side in [-1.0, 1.0]:
		_k_tower(Vector3(side * 4.65, 0.0, -7.5))
	# 城墙前民宅（中世纪都铎式半木结构，压低高度保证屋顶完整入镜）
	_k_house(Vector3(-11.0, 0.0, -8.15), 3.5, 2.8, 2.2, 1.35, _p("roof"), 0.0)
	_k_house(Vector3(11.0, 0.0, -8.15), 3.5, 2.8, 2.2, 1.35, _p("roof_b"), 0.0)
	_k_house(Vector3(-7.5, 0.0, -8.8), 2.6, 2.4, 1.8, 1.1, _p("roof_b"), 0.10)
	_k_house(Vector3(7.5, 0.0, -8.8), 2.6, 2.4, 1.8, 1.1, _p("roof"), -0.10)
	# 两侧市集摊
	_k_stall(Vector3(-10.6, 0.0, -3.4), 0.30, _p("cloth"), "bread")
	_k_stall(Vector3(10.6, 0.0, -3.4), -0.30, _p("accent"), "goods")
	# 木柱挂灯
	for lp in [Vector3(-8.9, 0.0, -1.1), Vector3(8.9, 0.0, -1.1), Vector3(-9.2, 0.0, 5.0), Vector3(9.2, 0.0, 5.0)]:
		_k_lamp(lp)
	# 水井（左后）
	_k_well(Vector3(-11.4, 0.0, 3.6))
	# 货物
	for bp in [Vector3(-8.7, 0.0, -4.3), Vector3(-8.1, 0.0, -4.1), Vector3(11.9, 0.0, -2.3), Vector3(12.2, 0.0, 4.6)]:
		_barrel(self, bp, 0.95, _p("wood"), _p("iron"))
	_crate(self, Vector3(-12.2, 0.0, -2.2), 0.9, 0.2, _p("wood"))
	_crate(self, Vector3(8.0, 0.0, -4.4), 0.9, -0.25, _p("wood"))
	_crate(self, Vector3(8.55, 0.0, -4.55), 0.72, 0.15, _p("wood_hi"))
	_sack(self, Vector3(-11.9, 0.0, -1.4), 1.0)
	_sack(self, Vector3(12.1, 0.0, 3.9), 0.9)
	# 空中彩旗（两串，横跨广场上空但不挡中心标题）
	_rope_flags(self, Vector3(-4.1, 4.45, -8.2), Vector3(-11.4, 4.15, -8.0), 0.55, [_p("cloth"), _p("accent"), _p("gold"), _p("plaster")], 7)
	_rope_flags(self, Vector3(4.1, 4.45, -8.2), Vector3(11.4, 4.15, -8.0), 0.55, [_p("cloth"), _p("accent"), _p("gold"), _p("plaster")], 7)
	# 近景两侧花坛矮石墩
	for side in [-1.0, 1.0]:
		_k_planter(Vector3(side * 12.7, 0.0, 6.3))


func _k_tower(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	g.scale = Vector3(0.96, 0.82, 0.96)
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi")
	_cyl(g, Vector3(0.0, 0.45, 0.0), 1.62, 1.72, 0.90, dk * 1.05, Vector3.ZERO, 16)
	_cyl(g, Vector3(0.0, 1.42, 0.0), 1.42, 1.54, 1.10, stone * 0.86, Vector3.ZERO, 16)
	_cyl(g, Vector3(0.0, 2.78, 0.0), 1.36, 1.42, 1.65, stone * 0.92, Vector3.ZERO, 16)
	_cyl(g, Vector3(0.0, 3.62, 0.0), 1.52, 1.46, 0.20, hi * 0.72, Vector3.ZERO, 16)
	# 砌石腰线
	for y in [0.92, 1.98, 3.30]:
		_cyl(g, Vector3(0.0, y, 0.0), 1.47, 1.47, 0.09, dk * 1.1, Vector3.ZERO, 16, {"ink": 0.45})
	# 城垛
	for i in 8:
		var a: float = float(i) * TAU / 8.0
		var c := _grp(g, Vector3(cos(a) * 1.34, 0.0, sin(a) * 1.34), -a + PI * 0.5)
		_box(c, Vector3(0.0, 3.88, 0.0), Vector3(0.62, 0.48, 0.52), stone * 0.90)
	# 锥顶
	_cyl(g, Vector3(0.0, 4.68, 0.0), 0.12, 1.52, 1.42, _p("roof_b"), Vector3.ZERO, 16)
	_cyl(g, Vector3(0.0, 5.42, 0.0), 0.10, 0.16, 0.14, _p("gold"), Vector3.ZERO, 8)
	_ball(g, Vector3(0.0, 5.54, 0.0), Vector3(0.13, 0.13, 0.13), _p("gold"))
	# 箭窗（暖光）
	for i in 3:
		var a2: float = (float(i) - 1.0) * 0.72
		var wx: float = sin(a2) * 1.40
		var wz: float = cos(a2) * 1.40
		_box(g, Vector3(wx, 2.75, wz), Vector3(0.20, 0.46, 0.12), dk * 0.7, Vector3(0.0, a2, 0.0))
		_box(g, Vector3(wx * 1.01, 2.75, wz * 1.01), Vector3(0.10, 0.28, 0.14), _p("glow"), Vector3(0.0, a2, 0.0), {"glow": 1.3, "ink": 0.2})
	# 旗杆
	_cyl(g, Vector3(0.0, 5.85, 0.0), 0.035, 0.05, 1.0, _p("wood_dk"), Vector3.ZERO, 6)
	_banner(g, Vector3(0.36, 6.15, 0.0), 0.0, 0.72, 0.85, _p("cloth"), _p("gold"), false)
	# 拱门石框（面向广场）
	_torus(g, Vector3(0.0, 1.35, 1.42), 0.68, 0.98, hi * 0.60, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 16})
	_box(g, Vector3(0.0, 1.30, 1.40), Vector3(0.72, 1.15, 0.16), dk * 0.75)
	_omni(g, Vector3(0.0, 2.0, 2.4), _p("glow"), 0.8, 4.5)


func _k_house(pos: Vector3, w: float, d: float, wall_h: float, roof_h: float, roof_col: Color, yaw: float) -> void:
	var g := _grp(self, pos, yaw)
	var stone: Color = _p("stone")
	var plaster: Color = _p("plaster")
	var wood: Color = _p("wood")
	var wood_dk: Color = _p("wood_dk")
	# 石基
	_box(g, Vector3(0.0, 0.30, 0.0), Vector3(w + 0.24, 0.60, d + 0.24), stone * 0.72)
	# 灰泥墙
	_box(g, Vector3(0.0, 0.60 + wall_h * 0.5, 0.0), Vector3(w, wall_h, d), plaster * 0.92)
	# 木构架
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(g, Vector3(sx * w * 0.5, 0.60 + wall_h * 0.5, sz * d * 0.5), Vector3(0.16, wall_h, 0.16), wood)
		_box(g, Vector3(sx * w * 0.5, 0.60 + wall_h * 0.33, 0.0), Vector3(0.14, 0.14, d + 0.05), wood)
	_box(g, Vector3(0.0, 0.60 + wall_h - 0.12, 0.0), Vector3(w + 0.10, 0.18, d + 0.10), wood_dk)
	_box(g, Vector3(0.0, 0.60 + 0.12, 0.0), Vector3(w + 0.05, 0.14, d + 0.05), wood)
	# 屋顶（人字顶，屋脊沿 Z 轴）
	var roof_y: float = 0.60 + wall_h + roof_h * 0.5
	_prism(g, Vector3(0.0, roof_y, 0.0), Vector3(w + 0.64, roof_h, d + 0.72), roof_col)
	# 屋脊与叠瓦条
	_box(g, Vector3(0.0, 0.60 + wall_h + roof_h + 0.03, 0.0), Vector3(0.20, 0.12, d + 0.80), roof_col.darkened(0.25))
	for i in 4:
		var fy: float = float(i + 1) / 5.0
		var rw: float = (w + 0.66) * (1.0 - fy)
		var yy: float = 0.60 + wall_h + roof_h * (1.0 - fy) + 0.005
		for sz in [-1.0, 1.0]:
			_box(g, Vector3(sz * rw * 0.30, yy + 0.05, 0.0), Vector3(0.16, 0.05, d + 0.74), roof_col.lightened(0.10 * (i % 2)), Vector3.ZERO, {"ink": 0.35})
	# 烟囱
	_box(g, Vector3(w * 0.26, 0.60 + wall_h + roof_h * 0.62, -d * 0.18), Vector3(0.42, 1.35, 0.42), stone * 0.78)
	_box(g, Vector3(w * 0.26, 0.60 + wall_h + roof_h * 0.62 + 0.72, -d * 0.18), Vector3(0.54, 0.12, 0.54), stone * 0.64)
	# 正面木筋斜撑（都铎式半木结构）
	var front_z: float = d * 0.5 + 0.02
	for sx in [-1.0, 1.0]:
		var x0: float = sx * w * 0.46
		var x1: float = sx * w * 0.06
		_limb(g, Vector3(x0, 0.70, front_z), Vector3(x1, 0.60 + wall_h - 0.18, front_z), 0.055, 0.055, wood, 6)
		_limb(g, Vector3(sx * w * 0.30, 0.70, front_z), Vector3(sx * w * 0.30, 0.60 + wall_h - 0.16, front_z), 0.050, 0.050, wood, 6)
	_box(g, Vector3(0.0, 0.60 + wall_h * 0.52, front_z), Vector3(w - 0.14, 0.09, 0.08), wood, Vector3.ZERO, {"ink": 0.45})
	# 正面窗（暖光）
	for i in 2:
		var wx: float = (-0.5 + float(i)) * w * 0.46
		if i == 0:
			continue
		_k_window(g, Vector3(wx, 0.60 + wall_h * 0.55, d * 0.5 + 0.02), 0.52, 0.62, wood_dk)
	# 门
	_box(g, Vector3(-w * 0.20, 0.60 + 0.58, d * 0.5 + 0.03), Vector3(0.62, 1.16, 0.10), wood_dk)
	_box(g, Vector3(-w * 0.20, 0.60 + 0.62, d * 0.5 + 0.075), Vector3(0.46, 0.98, 0.05), wood)
	_ball(g, Vector3(-w * 0.20 + 0.14, 0.60 + 0.56, d * 0.5 + 0.11), Vector3(0.05, 0.05, 0.04), _p("gold"))


func _k_window(parent: Node3D, pos: Vector3, w: float, h: float, frame_col: Color) -> void:
	_box(parent, pos, Vector3(w + 0.14, h + 0.14, 0.09), frame_col, Vector3.ZERO, {"ink": 0.45})
	_box(parent, pos + Vector3(0.0, 0.0, 0.055), Vector3(w, h, 0.05), _p("glow"), Vector3.ZERO, {"glow": 1.15, "ink": 0.2})
	_box(parent, pos + Vector3(0.0, 0.0, 0.085), Vector3(0.055, h, 0.04), frame_col, Vector3.ZERO, {"ink": 0.3})
	_box(parent, pos + Vector3(0.0, 0.0, 0.085), Vector3(w, 0.055, 0.04), frame_col, Vector3.ZERO, {"ink": 0.3})


func _k_lamp(pos: Vector3) -> void:
	_torch_post(self, pos, _p("wood"), _p("iron"), _p("glow"), 1.0)


func _k_stall(pos: Vector3, yaw: float, cloth_col: Color, kind: String) -> void:
	var g := _grp(self, pos, yaw)
	var wood: Color = _p("wood")
	var wood_dk: Color = _p("wood_dk")
	# 四柱
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(g, Vector3(sx * 1.35, 0.12, sz * 0.80), Vector3(0.30, 0.24, 0.30), _p("stone") * 0.70)
			_cyl(g, Vector3(sx * 1.35, 1.15, sz * 0.80), 0.07, 0.085, 2.0, wood, Vector3.ZERO, 8)
	# 柜台
	_box(g, Vector3(0.0, 0.78, 0.60), Vector3(2.75, 0.72, 0.42), wood)
	_box(g, Vector3(0.0, 1.16, 0.60), Vector3(2.90, 0.08, 0.52), wood_dk.lightened(0.2), Vector3.ZERO, {"ink": 0.5})
	# 斜布棚（条纹）
	var n: int = 5
	for i in n:
		var c: Color = cloth_col if i % 2 == 0 else _p("plaster") * 0.92
		var x: float = -1.25 + float(i) * (2.5 / float(n - 1))
		_box(g, Vector3(x, 2.22, -0.08), Vector3(2.5 / float(n) + 0.03, 0.06, 1.95), c, Vector3(deg_to_rad(-11.0), 0.0, 0.0), {"ink": 0.45})
	# 棚沿垂布
	for i in 4:
		var x2: float = -1.15 + float(i) * 0.77
		_prism(g, Vector3(x2, 1.72, 0.90), Vector3(0.44, 0.34, 0.04), cloth_col, Vector3(0.0, 0.0, PI), {"ink": 0.4})
	# 商品：面包 / 水果 / 杂货
	_ball(g, Vector3(-0.75, 1.28, 0.58), Vector3(0.20, 0.15, 0.15), Color(0.76, 0.52, 0.23))
	_ball(g, Vector3(-0.42, 1.28, 0.63), Vector3(0.19, 0.15, 0.15), Color(0.82, 0.60, 0.28))
	_ball(g, Vector3(0.42, 1.28, 0.60), Vector3(0.20, 0.17, 0.18), Color(0.58, 0.74, 0.25) if kind == "goods" else Color(0.74, 0.20, 0.16))
	_ball(g, Vector3(0.78, 1.28, 0.56), Vector3(0.17, 0.15, 0.16), Color(0.74, 0.20, 0.16))
	_cyl(g, Vector3(1.05, 1.34, 0.55), 0.10, 0.13, 0.28, _p("roof_b"), Vector3.ZERO, 8)
	_box(g, Vector3(0.05, 1.30, 0.55), Vector3(0.36, 0.16, 0.30), _p("wood_hi"))
	_omni(g, Vector3(0.0, 2.1, 0.4), _p("glow"), 0.7, 4.5)


func _k_well(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var stone: Color = _p("stone")
	_cyl(g, Vector3(0.0, 0.34, 0.0), 0.92, 1.02, 0.68, stone * 0.78, Vector3.ZERO, 14)
	_cyl(g, Vector3(0.0, 0.70, 0.0), 1.06, 1.06, 0.14, _p("stone_hi") * 0.72, Vector3.ZERO, 14)
	_cyl(g, Vector3(0.0, 0.72, 0.0), 0.70, 0.70, 0.04, Color(0.08, 0.18, 0.28), Vector3.ZERO, 14)
	for sx in [-1.0, 1.0]:
		_cyl(g, Vector3(sx * 0.90, 1.20, 0.0), 0.08, 0.10, 1.55, _p("wood"), Vector3.ZERO, 8)
	_cyl(g, Vector3(0.0, 1.94, 0.0), 0.10, 0.10, 2.15, _p("wood_dk"), Vector3(0.0, 0.0, PI * 0.5), 8)
	_prism(g, Vector3(0.0, 2.38, 0.0), Vector3(2.35, 0.72, 1.25), _p("roof_b"), Vector3(0.0, PI * 0.5, 0.0))
	_cyl(g, Vector3(0.0, 1.25, 0.0), 0.055, 0.055, 1.0, Color(0.62, 0.55, 0.38), Vector3.ZERO, 6)
	_cyl(g, Vector3(0.0, 0.62, 0.0), 0.16, 0.13, 0.28, _p("wood"), Vector3.ZERO, 8)


func _k_planter(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	_box(g, Vector3(0.0, 0.26, 0.0), Vector3(1.0, 0.52, 1.0), _p("stone") * 0.72)
	_box(g, Vector3(0.0, 0.54, 0.0), Vector3(1.12, 0.10, 1.12), _p("stone_hi") * 0.60)
	_ball(g, Vector3(-0.18, 0.82, 0.06), Vector3(0.42, 0.34, 0.42), _p("leaf"))
	_ball(g, Vector3(0.22, 0.86, -0.10), Vector3(0.38, 0.36, 0.38), _p("leaf_hi"))
	_ball(g, Vector3(0.02, 0.78, 0.22), Vector3(0.30, 0.26, 0.30), _p("leaf") * 1.08)
	for i in 3:
		_ball(g, Vector3(-0.22 + float(i) * 0.22, 1.02, 0.04 + 0.10 * float(i % 2)), Vector3(0.075, 0.075, 0.075), _p("cloth_hi"))


# ================================================================ 1 精灵之森

func _build_elf() -> void:
	# 巨树环抱（侧面大树退到石栏外，避免树冠在近景视角下遮住广场）
	_e_tree(Vector3(-11.4, 0.0, -7.4), 8.6, 1.00)
	_e_tree(Vector3(11.4, 0.0, -7.4), 8.4, 1.00)
	_e_tree(Vector3(-6.0, 0.0, -9.8), 8.8, 0.90)
	_e_tree(Vector3(6.2, 0.0, -9.8), 8.8, 0.90)
	_e_tree(Vector3(-13.6, 0.0, -1.0), 7.4, 0.86)
	_e_tree(Vector3(13.6, 0.0, -1.0), 7.6, 0.86)
	# 灌木丛与蕨类
	for bp in [Vector3(-8.6, 0.0, -4.3), Vector3(8.6, 0.0, -4.4), Vector3(-9.2, 0.0, 4.4), Vector3(9.2, 0.0, 4.5),
			Vector3(-12.6, 0.0, -2.4), Vector3(12.6, 0.0, -2.2), Vector3(-7.8, 0.0, 6.9), Vector3(7.8, 0.0, 6.9)]:
		_e_bush(bp, 0.85 + _rng.randf() * 0.25)
	# 发光蘑菇簇
	for mp in [Vector3(-9.8, 0.0, -2.2), Vector3(9.6, 0.0, -2.6), Vector3(-12.6, 0.0, 5.8), Vector3(12.4, 0.0, 5.6), Vector3(-3.4, 0.0, 6.9), Vector3(3.4, 0.0, 6.9)]:
		_e_mushrooms(mp, 1.0)
	# 林间灯柱（藤蔓缠绕的木桩灯）
	for lp in [Vector3(-8.4, 0.0, 2.0), Vector3(8.6, 0.0, 2.1)]:
		_e_lamp(lp)
	# 倒木与树桩
	_cyl(self, Vector3(-10.2, 0.36, 4.9), 0.38, 0.44, 1.8, _p("wood"), Vector3(0.0, 0.4, PI * 0.5), 10)
	_ball(self, Vector3(-9.3, 0.40, 5.4), Vector3(0.42, 0.30, 0.42), _p("leaf"))
	# 远古立石阵（两侧后方）
	for i in 4:
		var sx: float = -1.0 if i < 2 else 1.0
		var zz: float = -4.8 + float(i % 2) * 1.25
		var g := _grp(self, Vector3(sx * 7.4, 0.0, zz), 0.0)
		_box(g, Vector3(0.0, 0.95, 0.0), Vector3(0.62, 1.9, 0.46), _p("stone") * 0.74, Vector3(0.0, 0.0, 0.07 * sx))
		_box(g, Vector3(0.0, 1.30, 0.24), Vector3(0.10, 0.38, 0.04), _p("glow"), Vector3.ZERO, {"glow": 1.2, "ink": 0.1})
		_box(g, Vector3(0.0, 0.86, 0.24), Vector3(0.24, 0.08, 0.04), _p("glow"), Vector3.ZERO, {"glow": 1.2, "ink": 0.1})
		_ball(g, Vector3(0.0, 1.95, 0.0), Vector3(0.34, 0.16, 0.30), _p("leaf"))
	# 萤火虫光点
	for i in 10:
		var n := _ball_glow(self, Vector3(_rng.randf_range(-12.0, 12.0), _rng.randf_range(0.9, 2.6), _rng.randf_range(-5.5, 5.0)), Vector3(0.055, 0.055, 0.055), Color(0.72, 1.0, 0.5), 2.2)
		_add_float(n, 0.14, 0.9 + _rng.randf() * 0.7, 0.0)
	_omni(self, Vector3(-9.5, 1.9, 0.5), Color(0.58, 1.0, 0.55), 1.0, 7.0)
	_omni(self, Vector3(9.5, 1.9, 0.2), Color(0.58, 1.0, 0.55), 1.0, 7.0)


func _e_tree(pos: Vector3, height: float, trunk_r: float) -> void:
	var g := _grp(self, pos, _rng.randf() * TAU)
	var wood: Color = _p("wood")
	var wood_dk: Color = _p("wood_dk")
	var wood_hi: Color = _p("wood_hi")
	var leaf: Color = _p("leaf")
	var leaf_hi: Color = _p("leaf_hi")
	# 主干（分段收分）
	var top_y: float = height * 0.62
	var segs: int = 4
	for i in segs:
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var y0: float = 0.25 + t0 * (top_y - 0.25)
		var y1: float = 0.25 + t1 * (top_y - 0.25)
		var r0: float = trunk_r * (1.25 - 0.62 * t0)
		var r1: float = trunk_r * (1.25 - 0.62 * t1)
		var lean: Vector3 = Vector3(sin(t0 * 2.0) * 0.22, 0.0, cos(t0 * 1.6) * 0.16)
		_cyl(g, Vector3(lean.x, (y0 + y1) * 0.5, lean.z), r1, r0, y1 - y0, wood if i % 2 == 0 else wood.darkened(0.08), Vector3.ZERO, 12)
	# 板根
	for i in 5:
		var a: float = float(i) * TAU / 5.0 + 0.35
		var p1: Vector3 = Vector3(cos(a) * trunk_r * 1.75, 0.08, sin(a) * trunk_r * 1.75)
		var p2: Vector3 = Vector3(cos(a) * trunk_r * 1.0, 1.25, sin(a) * trunk_r * 1.0)
		_limb(g, p1, p2, 0.17 * trunk_r + 0.14, 0.10 * trunk_r + 0.08, wood_dk, 7)
	# 树皮棱（竖向窄板）
	for i in 6:
		var a2: float = float(i) * TAU / 6.0 + 0.2
		var bx: float = cos(a2) * trunk_r * 0.92
		var bz: float = sin(a2) * trunk_r * 0.92
		_box(g, Vector3(bx, 2.0, bz), Vector3(0.16, 2.9, 0.16), wood_hi * 0.85, Vector3(0.0, -a2, 0.0), {"ink": 0.5})
	# 枝干
	for i in 3:
		var a3: float = float(i) * TAU / 3.0 + 0.7
		var base: Vector3 = Vector3(0.0, top_y * 0.86, 0.0)
		var mid: Vector3 = Vector3(cos(a3) * trunk_r * 1.9, top_y * 1.02, sin(a3) * trunk_r * 1.9)
		var tip: Vector3 = Vector3(cos(a3) * trunk_r * 3.1, height * 0.86, sin(a3) * trunk_r * 3.1)
		_limb(g, base, mid, trunk_r * 0.42, trunk_r * 0.30, wood, 8)
		_limb(g, mid, tip, trunk_r * 0.30, trunk_r * 0.12, wood, 7)
	# 树冠：多层叶团
	var canopy: Array = [
		Vector3(0.0, height * 0.80, 0.0), Vector3(-1.1, height * 0.74, 0.4), Vector3(1.1, height * 0.75, -0.3),
		Vector3(0.3, height * 0.72, -1.1), Vector3(-0.4, height * 0.73, 1.1), Vector3(0.0, height * 0.92, 0.1),
		Vector3(-0.9, height * 0.86, -0.7), Vector3(0.9, height * 0.87, 0.7),
	]
	for i in canopy.size():
		var cp: Vector3 = canopy[i]
		var rad: float = (1.30 if i < 5 else 0.98) * (0.9 + 0.12 * trunk_r)
		_ball(g, cp, Vector3(rad, rad * 0.78, rad), leaf if i % 3 != 2 else leaf_hi, Vector3(0.0, float(i) * 0.7, 0.0), {"segs": 12})
	# 树冠亮叶簇
	for i in 4:
		var a4: float = float(i) * TAU / 4.0 + 0.6
		_ball(g, Vector3(cos(a4) * 1.05, height * 0.82 + 0.20 * float(i % 2), sin(a4) * 1.05), Vector3(0.46, 0.36, 0.46), leaf_hi, Vector3.ZERO, {"segs": 10})
	# 垂藤
	for i in 3:
		var a5: float = float(i) * TAU / 3.0
		var vx: float = cos(a5) * trunk_r * 2.2
		var vz: float = sin(a5) * trunk_r * 2.2
		_limb(g, Vector3(vx, height * 0.69, vz), Vector3(vx + 0.15 * sin(a5), height * 0.46, vz + 0.12), 0.035, 0.02, leaf.darkened(0.1), 5, {"ink": 0.4})
		_ball(g, Vector3(vx + 0.15 * sin(a5), height * 0.45, vz + 0.12), Vector3(0.10, 0.16, 0.10), leaf_hi, Vector3.ZERO, {"segs": 8})


func _e_bush(pos: Vector3, s: float) -> void:
	var g := _grp(self, pos, _rng.randf() * TAU)
	var leaf: Color = _p("leaf")
	var leaf_hi: Color = _p("leaf_hi")
	_ball(g, Vector3(0.0, 0.34 * s, 0.0), Vector3(0.56, 0.40, 0.56) * s, leaf)
	_ball(g, Vector3(0.42 * s, 0.30 * s, 0.18 * s), Vector3(0.42, 0.34, 0.42) * s, leaf_hi)
	_ball(g, Vector3(-0.36 * s, 0.28 * s, -0.20 * s), Vector3(0.40, 0.32, 0.40) * s, leaf * 1.10)
	# 蕨叶
	for i in 5:
		var a: float = float(i) * TAU / 5.0 + 0.4
		var tip: Vector3 = Vector3(cos(a) * 0.92 * s, 0.55 * s, sin(a) * 0.92 * s)
		_limb(g, Vector3(cos(a) * 0.24 * s, 0.20 * s, sin(a) * 0.24 * s), tip, 0.055 * s, 0.012 * s, leaf_hi, 5)
	for i in 3:
		_ball(g, Vector3(0.25 * (float(i) - 1.0), 0.58 * s, 0.30 * s), Vector3(0.06, 0.06, 0.06) * s, _p("cloth_hi"))


func _e_mushrooms(pos: Vector3, s: float) -> void:
	var g := _grp(self, pos, 0.0)
	for i in 4:
		var off := Vector3(float(i - 1) * 0.28 + _rng.randf_range(-0.08, 0.08), 0.0, _rng.randf_range(-0.20, 0.20)) * s
		var h: float = (0.34 + 0.14 * float(i % 2)) * s
		_cyl(g, off + Vector3(0.0, h * 0.5, 0.0), 0.055 * s, 0.075 * s, h, Color(0.74, 0.72, 0.60), Vector3.ZERO, 7)
		_ball_glow(g, off + Vector3(0.0, h + 0.05 * s, 0.0), Vector3(0.20, 0.10, 0.20) * s, Color(0.18, 0.48, 0.46), 0.85)
		_ball_glow(g, off + Vector3(0.0, h + 0.05 * s, 0.0), Vector3(0.09, 0.06, 0.09) * s, Color(0.36, 0.66, 0.62), 0.9)
	_omni(g, Vector3(0.0, 0.55 * s, 0.2), Color(0.45, 0.95, 0.9), 0.5, 2.6)


func _e_lamp(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	_cyl(g, Vector3(0.0, 1.05, 0.0), 0.08, 0.12, 2.1, _p("wood"), Vector3.ZERO, 8)
	_limb(g, Vector3(0.0, 2.0, 0.0), Vector3(0.42, 2.16, 0.0), 0.055, 0.045, _p("wood"), 6)
	_limb(g, Vector3(0.42, 2.16, 0.0), Vector3(0.42, 1.82, 0.0), 0.025, 0.025, _p("wood_dk"), 5)
	_ball_glow(g, Vector3(0.42, 1.66, 0.0), Vector3(0.17, 0.21, 0.17), Color(0.56, 0.80, 0.36), 1.15)
	_torus(g, Vector3(0.42, 1.66, 0.0), 0.16, 0.22, _p("wood_dk"), Vector3.ZERO, Vector3.ONE, {"rings": 12})
	_omni(g, Vector3(0.42, 1.7, 0.0), Color(0.68, 0.92, 0.5), 0.7, 4.2)
	# 藤蔓
	_limb(g, Vector3(0.10, 0.2, 0.08), Vector3(-0.08, 1.2, -0.08), 0.028, 0.022, _p("leaf_hi"), 5, {"ink": 0.4})
	_ball(g, Vector3(-0.08, 1.25, -0.08), Vector3(0.13, 0.10, 0.13), _p("leaf_hi"), Vector3.ZERO, {"segs": 8})


# ================================================================ 2 矮人国

func _build_dwarf() -> void:
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi")
	var iron: Color = _p("iron")
	var gold: Color = _p("gold")
	# 后墙：巨石砌筑山门
	for side in [-1.0, 1.0]:
		_box(self, Vector3(side * 9.7, 1.95, -9.2), Vector3(8.6, 3.9, 1.05), stone * 0.78)
		_box(self, Vector3(side * 9.7, 0.42, -9.2), Vector3(8.8, 0.84, 1.26), dk * 1.08)
		_box(self, Vector3(side * 9.7, 4.02, -9.2), Vector3(8.8, 0.26, 1.22), hi * 0.62)
		# 大块条石横竖缝
		for i in 4:
			_box(self, Vector3(side * (6.0 + float(i) * 2.3), 2.2, -8.65), Vector3(0.14, 2.8, 0.12), dk * 0.92, Vector3.ZERO, {"ink": 0.4})
		for yy in [1.35, 2.65]:
			_box(self, Vector3(side * 9.6, yy, -8.65), Vector3(8.1, 0.10, 0.10), dk * 0.92, Vector3.ZERO, {"ink": 0.35})
		# 墙顶锯齿垛
		for i in 5:
			_box(self, Vector3(side * (6.2 + float(i) * 1.72), 4.34, -9.2), Vector3(0.82, 0.48, 1.0), stone * 0.86)
	# 中央山门巨框（在传送门后方，高大厚重）
	_box(self, Vector3(0.0, 2.9, -9.0), Vector3(4.2, 5.8, 1.25), dk * 1.18)
	_box(self, Vector3(0.0, 5.6, -9.0), Vector3(4.9, 0.6, 1.5), stone * 0.84)
	_box(self, Vector3(0.0, 5.98, -9.0), Vector3(2.4, 0.34, 1.2), stone * 0.70)
	# 门框两侧方塔
	for side in [-1.0, 1.0]:
		_d_tower(Vector3(side * 4.35, 0.0, -8.75))
	# 两侧石柱廊
	for side in [-1.0, 1.0]:
		for zz in [-4.4, 0.2, 4.4]:
			_d_pillar(Vector3(side * 10.9, 0.0, zz))
	# 铁匠炉（左后）
	_d_forge(Vector3(-10.2, 0.0, -2.9))
	# 铁砧与工具架
	_d_anvil(Vector3(-8.3, 0.0, -2.7))
	for sx in [-1.0, 1.0]:
		_barrel(self, Vector3(9.7 + sx * 0.15, 0.0, 4.0 + (0.3 if sx > 0.0 else 0.0)), 1.05, _p("wood"), iron)
	_barrel(self, Vector3(10.6, 0.0, 4.5), 0.9, _p("wood"), iron)
	_crate(self, Vector3(8.5, 0.0, 4.6), 0.95, 0.2, _p("wood"))
	_crate(self, Vector3(11.4, 0.0, 3.1), 0.8, -0.15, _p("wood_hi"))
	_barrel(self, Vector3(-11.8, 0.0, 4.4), 0.95, _p("wood"), iron)
	# 巨大齿轮组（右壁）
	_d_gear(Vector3(11.6, 2.2, -7.9), 1.45, 12, 0.0)
	_d_gear(Vector3(9.8, 1.6, -7.85), 0.92, 9, 0.25)
	# 挂旗与火把
	for side in [-1.0, 1.0]:
		_banner(self, Vector3(side * 7.0, 3.85, -8.55), 0.0, 1.0, 1.8, _p("cloth"), gold)
		_torch_post(self, Vector3(side * 8.2, 0.0, -0.6), _p("wood"), iron, _p("glow"), 1.15)
		_fire_bowl(self, Vector3(side * 12.4, 0.0, -5.4), _p("iron") * 1.1, _p("glow"), 0.95, true)
	# 铁轨与小矿车（右后）
	_d_minecart(Vector3(7.0, 0.0, -5.7))
	# 石阶高台边角
	for side in [-1.0, 1.0]:
		_box(self, Vector3(side * 12.9, 0.22, 6.2), Vector3(1.1, 0.44, 1.1), dk * 1.05)
		_fire_bowl(self, Vector3(side * 12.9, 0.44, 6.2), iron, _p("glow"), 0.85, true)


func _d_tower(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi")
	var iron: Color = _p("iron")
	_box(g, Vector3(0.0, 0.42, 0.0), Vector3(2.5, 0.84, 2.5), dk * 1.08)
	_box(g, Vector3(0.0, 2.3, 0.0), Vector3(2.05, 3.0, 2.05), stone * 0.82)
	_box(g, Vector3(0.0, 3.9, 0.0), Vector3(2.3, 0.28, 2.3), hi * 0.64)
	for y in [1.45, 2.75]:
		_box(g, Vector3(0.0, y, 0.0), Vector3(2.13, 0.12, 2.13), iron * 1.05, Vector3.ZERO, {"ink": 0.45})
	# 角盔式铜顶
	_cyl(g, Vector3(0.0, 4.44, 0.0), 0.55, 1.22, 0.86, _p("roof_b") * 1.15, Vector3.ZERO, 4)
	_cyl(g, Vector3(0.0, 4.96, 0.0), 0.08, 0.14, 0.22, _p("gold"), Vector3.ZERO, 8)
	_ball(g, Vector3(0.0, 5.10, 0.0), Vector3(0.16, 0.16, 0.16), _p("gold"))
	# 正面炉窗
	_box(g, Vector3(0.0, 2.45, 1.04), Vector3(0.72, 0.95, 0.12), dk * 0.70)
	_box(g, Vector3(0.0, 2.45, 1.10), Vector3(0.50, 0.72, 0.08), _p("glow"), Vector3.ZERO, {"glow": 1.2, "ink": 0.2})
	for sx in [-1.0, 1.0]:
		_box(g, Vector3(sx * 0.22, 2.45, 1.16), Vector3(0.07, 0.78, 0.06), iron)
		_box(g, Vector3(0.0, 2.45 + sx * 0.24, 1.16), Vector3(0.56, 0.07, 0.06), iron)
	# 角饰
	for sx in [-1.0, 1.0]:
		_limb(g, Vector3(sx * 0.95, 3.95, 0.0), Vector3(sx * 1.42, 4.30, 0.0), 0.14, 0.10, iron, 7)
		_limb(g, Vector3(sx * 1.42, 4.30, 0.0), Vector3(sx * 1.38, 4.78, 0.0), 0.10, 0.025, hi * 0.80, 7)
	_omni(g, Vector3(0.0, 2.5, 1.9), _p("glow"), 0.85, 4.2)


func _d_pillar(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi")
	var iron: Color = _p("iron")
	_box(g, Vector3(0.0, 0.26, 0.0), Vector3(1.62, 0.52, 1.62), dk * 1.04)
	_box(g, Vector3(0.0, 0.60, 0.0), Vector3(1.36, 0.20, 1.36), hi * 0.66)
	_cyl(g, Vector3(0.0, 1.98, 0.0), 0.54, 0.62, 2.72, stone * 0.86, Vector3.ZERO, 10)
	for y in [1.02, 1.98, 2.94]:
		_cyl(g, Vector3(0.0, y, 0.0), 0.655, 0.655, 0.13, iron * 1.18, Vector3.ZERO, 10, {"ink": 0.5})
		_cyl(g, Vector3(0.0, y, 0.0), 0.66, 0.66, 0.045, _p("gold"), Vector3.ZERO, 10, {"ink": 0.3})
	# 柱头
	_box(g, Vector3(0.0, 3.46, 0.0), Vector3(1.28, 0.26, 1.28), hi * 0.70)
	_box(g, Vector3(0.0, 3.70, 0.0), Vector3(1.56, 0.24, 1.56), stone * 0.80)
	# 符文条
	for i in 3:
		_box(g, Vector3(0.0, 1.45 + float(i) * 0.42, 0.55), Vector3(0.26, 0.09, 0.05), _p("glow"), Vector3.ZERO, {"glow": 1.1, "ink": 0.15})
	for sx in [-1.0, 1.0]:
		_box(g, Vector3(sx * 0.56, 1.80, 0.0), Vector3(0.05, 0.26, 0.12), _p("glow"), Vector3.ZERO, {"glow": 1.0, "ink": 0.15})


func _d_forge(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.2)
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var iron: Color = _p("iron")
	var glow: Color = _p("glow")
	# 炉体
	_box(g, Vector3(0.0, 0.30, 0.0), Vector3(3.1, 0.60, 2.1), dk * 1.08)
	_box(g, Vector3(0.0, 1.36, 0.0), Vector3(2.5, 1.55, 1.7), stone * 0.80)
	_box(g, Vector3(0.0, 2.22, -0.15), Vector3(2.9, 0.35, 1.9), stone * 0.66)
	# 炉口（拱形+炉火）
	_box(g, Vector3(0.0, 1.36, 0.86), Vector3(1.35, 1.20, 0.14), dk * 0.60)
	_box(g, Vector3(0.0, 1.32, 0.90), Vector3(0.98, 0.86, 0.10), glow, Vector3.ZERO, {"glow": 1.8, "ink": 0.15})
	_torus(g, Vector3(0.0, 1.78, 0.86), 0.50, 0.72, stone * 0.68, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 14})
	_flame(g, Vector3(0.0, 0.95, 1.02), 1.05, glow)
	_omni(g, Vector3(0.0, 1.45, 1.55), glow, 2.1, 6.8)
	# 烟囱罩
	_box(g, Vector3(0.0, 2.80, -0.30), Vector3(1.75, 0.85, 1.35), iron * 1.20)
	_box(g, Vector3(0.0, 3.45, -0.35), Vector3(1.25, 1.05, 1.05), iron * 1.04)
	_box(g, Vector3(0.0, 4.02, -0.35), Vector3(1.45, 0.16, 1.25), _p("gold") * 0.75)
	# 风箱
	_ball(g, Vector3(-1.72, 1.08, 0.25), Vector3(0.42, 0.36, 0.62), _p("wood"))
	_ball(g, Vector3(-1.95, 1.08, 0.25), Vector3(0.22, 0.26, 0.45), _p("wood_dk"))
	_limb(g, Vector3(-1.55, 1.08, 0.72), Vector3(-0.78, 1.12, 0.92), 0.09, 0.06, iron, 6)
	# 炉边铁钳与铁锭
	_limb(g, Vector3(1.35, 0.15, 0.95), Vector3(1.75, 1.05, 0.92), 0.035, 0.025, iron, 5)
	_limb(g, Vector3(1.48, 0.16, 0.90), Vector3(1.88, 1.02, 0.85), 0.035, 0.02, iron, 5)
	_box(g, Vector3(1.60, 0.13, 0.40), Vector3(0.62, 0.18, 0.34), _p("iron_hi") * 0.9)
	_box(g, Vector3(1.58, 0.30, 0.40), Vector3(0.56, 0.16, 0.30), _p("iron_hi") * 1.05)


func _d_anvil(pos: Vector3) -> void:
	var g := _grp(self, pos, -0.2)
	var iron: Color = _p("iron") * 1.15
	var hi: Color = _p("iron_hi")
	_cyl(g, Vector3(0.0, 0.28, 0.0), 0.42, 0.50, 0.56, _p("wood"), Vector3.ZERO, 10)
	_cyl(g, Vector3(0.0, 0.58, 0.0), 0.36, 0.42, 0.10, _p("wood_dk"), Vector3.ZERO, 10)
	_box(g, Vector3(0.0, 0.76, 0.0), Vector3(0.50, 0.28, 0.42), iron)
	_box(g, Vector3(0.0, 0.96, 0.0), Vector3(1.04, 0.22, 0.48), hi)
	_box(g, Vector3(0.0, 0.90, 0.0), Vector3(0.70, 0.12, 0.34), iron)
	_cyl(g, Vector3(-0.62, 0.96, 0.0), 0.10, 0.18, 0.42, hi, Vector3(0.0, 0.0, PI * 0.5), 8)
	# 锤子
	_limb(g, Vector3(0.70, 0.20, 0.25), Vector3(0.95, 0.92, 0.05), 0.045, 0.04, _p("wood_hi"), 6)
	_box(g, Vector3(0.98, 0.98, 0.02), Vector3(0.38, 0.20, 0.24), iron, Vector3(0.0, 0.3, -0.2))


func _d_gear(pos: Vector3, r: float, teeth: int, phase: float) -> void:
	var g := _grp(self, pos, 0.0)
	var iron: Color = _p("iron") * 1.18
	var dk: Color = _p("iron") * 0.82
	_cyl(g, Vector3.ZERO, r * 0.88, r * 0.88, 0.20, iron, Vector3(PI * 0.5, 0.0, 0.0), 16)
	_cyl(g, Vector3(0.0, 0.0, 0.12), r * 0.28, r * 0.28, 0.16, dk, Vector3(PI * 0.5, 0.0, 0.0), 10)
	for i in teeth:
		var a: float = float(i) * TAU / float(teeth) + phase
		_box(g, Vector3(cos(a) * r * 0.92, sin(a) * r * 0.92, 0.0), Vector3(r * 0.22, r * 0.18, 0.22), iron, Vector3(0.0, 0.0, a), {"ink": 0.55})
	for i in 4:
		var a2: float = float(i) * TAU / 4.0 + phase + 0.4
		_cyl(g, Vector3(cos(a2) * r * 0.48, sin(a2) * r * 0.48, 0.10), r * 0.11, r * 0.11, 0.10, dk, Vector3(PI * 0.5, 0.0, 0.0), 8)


func _d_minecart(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.25)
	var iron: Color = _p("iron") * 1.12
	# 轨道
	for sx in [-1.0, 1.0]:
		_box(g, Vector3(0.0, 0.07, sx * 0.38), Vector3(3.6, 0.08, 0.10), _p("iron_hi") * 0.72)
	for i in 5:
		_box(g, Vector3(-1.4 + float(i) * 0.70, 0.04, 0.0), Vector3(0.16, 0.07, 1.05), _p("wood_dk"))
	# 车斗
	_box(g, Vector3(0.0, 0.58, 0.0), Vector3(1.25, 0.68, 0.86), iron)
	_box(g, Vector3(0.0, 0.90, 0.0), Vector3(1.38, 0.12, 1.0), _p("iron_hi") * 0.95)
	_box(g, Vector3(0.0, 0.38, 0.0), Vector3(1.1, 0.16, 0.72), _p("iron") * 0.82)
	_box(g, Vector3(0.0, 0.92, 0.0), Vector3(0.98, 0.22, 0.64), _p("iron") * 0.82)
	for sx in [-1.0, 1.0]:
		_cyl(g, Vector3(sx * 0.46, 0.26, 0.48), 0.24, 0.24, 0.12, _p("wood_dk"), Vector3(PI * 0.5, 0.0, 0.0), 10)
		_cyl(g, Vector3(sx * 0.46, 0.26, -0.48), 0.24, 0.24, 0.12, _p("wood_dk"), Vector3(PI * 0.5, 0.0, 0.0), 10)
	# 矿石
	for i in 5:
		var ox: float = -0.40 + float(i) * 0.20
		var oz: float = 0.16 * sin(float(i) * 1.7)
		var ch: float = 0.22 + 0.08 * float(i % 2)
		_box(g, Vector3(ox, 1.02 + ch * 0.2, oz), Vector3(ch * 1.1, ch, ch), _p("stone_dk") * 1.25 if i % 2 == 0 else _p("iron") * 1.15,
			Vector3(0.2 * float(i), 0.5 * float(i), 0.3), {"ink": 0.55})
	_ball(g, Vector3(0.18, 1.08, 0.05), Vector3(0.15, 0.12, 0.14), _p("glow"), Vector3.ZERO, {"glow": 1.2, "ink": 0.2})


# ================================================================ 3 女巫谷

func _build_witch() -> void:
	# 歪斜女巫小屋（左后）+ 小药屋（右后）
	_w_hut(Vector3(-10.4, 0.0, -4.0), 0.16, 1.0)
	_w_hut(Vector3(10.6, 0.0, -4.8), -0.20, 0.74)
	# 大坩埚（右侧）
	_w_cauldron(Vector3(9.2, 0.0, -0.9))
	# 水晶簇
	_w_crystals(Vector3(-11.9, 0.0, 1.0), 1.25, Color(0.72, 0.42, 1.0))
	_w_crystals(Vector3(12.0, 0.0, 2.2), 1.05, Color(0.48, 0.92, 0.96))
	_w_crystals(Vector3(-8.8, 0.0, -5.0), 0.82, Color(0.86, 0.46, 1.0))
	# 枯树
	_w_tree(Vector3(-9.4, 0.0, 5.5), 5.6, 0.78)
	_w_tree(Vector3(10.8, 0.0, 5.3), 5.8, 0.82)
	_w_tree(Vector3(-12.6, 0.0, -0.6), 5.0, 0.70)
	_w_tree(Vector3(12.7, 0.0, -1.2), 5.2, 0.74)
	# 歪斜围栏与蜡烛
	_w_fence(Vector3(-12.6, 0.0, 3.0), Vector3(-12.2, 0.0, 5.9), 5)
	_w_fence(Vector3(8.1, 0.0, 6.4), Vector3(11.8, 0.0, 6.2), 5)
	for cp in [Vector3(-8.2, 0.0, -1.9), Vector3(7.8, 0.0, -2.3), Vector3(-8.0, 0.0, 3.2), Vector3(8.2, 0.0, 3.3),
			Vector3(-11.4, 0.0, 4.8), Vector3(11.6, 0.0, 4.9)]:
		_w_candles(cp)
	# 路边药草/毒菇
	for mp in [Vector3(-7.4, 0.0, 4.4), Vector3(7.2, 0.0, 4.5), Vector3(-12.9, 0.0, -3.2), Vector3(12.8, 0.0, 0.4)]:
		_w_mushrooms(mp, 1.0)
	# 漂浮鬼火
	for i in 7:
		var wisp := _ball_glow(self, Vector3(_rng.randf_range(-11.0, 11.0), _rng.randf_range(1.0, 2.4), _rng.randf_range(-5.0, 4.5)),
			Vector3(0.09, 0.12, 0.09), Color(0.72, 0.42, 1.0), 2.0)
		_add_float(wisp, 0.18, 0.8 + _rng.randf() * 0.6, 0.0)
	_omni(self, Vector3(-9.6, 1.8, -1.0), Color(0.76, 0.42, 1.0), 1.2, 7.5)
	_omni(self, Vector3(9.4, 1.6, 0.5), Color(0.42, 0.95, 0.80), 0.9, 6.0)


func _w_hut(pos: Vector3, lean: float, s: float) -> void:
	var g := _grp(self, pos, lean * 2.2)
	var body := _grp(g, Vector3.ZERO, 0.0)
	body.rotation.z = lean
	var wood: Color = _p("wood")
	var wood_dk: Color = _p("wood_dk")
	var wood_hi: Color = _p("wood_hi")
	var plaster: Color = _p("plaster")
	var roof: Color = _p("roof")
	var w: float = 3.3 * s
	var d: float = 2.6 * s
	var wall_h: float = 2.2 * s
	# 石基
	_box(body, Vector3(0.0, 0.28 * s, 0.0), Vector3(w + 0.28, 0.56 * s, d + 0.28), _p("stone") * 0.66)
	# 灰泥墙（歪斜）
	_box(body, Vector3(0.0, 0.56 * s + wall_h * 0.5, 0.0), Vector3(w, wall_h, d), plaster * 0.86)
	# 木构架
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(body, Vector3(sx * w * 0.5, 0.56 * s + wall_h * 0.5, sz * d * 0.5), Vector3(0.15 * s, wall_h, 0.15 * s), wood_dk)
		_box(body, Vector3(sx * w * 0.5, 0.56 * s + wall_h * 0.35, 0.0), Vector3(0.12 * s, 0.12 * s, d + 0.06), wood)
	_box(body, Vector3(0.0, 0.56 * s + wall_h - 0.10 * s, 0.0), Vector3(w + 0.12, 0.16 * s, d + 0.12), wood_dk)
	# 歪扭尖顶（两段锥叠）
	var roof_base: float = 0.56 * s + wall_h
	_cyl(body, Vector3(0.0, roof_base + 0.52 * s, 0.0), 1.70 * s, 2.15 * s, 1.05 * s, roof, Vector3(0.0, 0.2, 0.0), 7)
	var top := _grp(body, Vector3(0.16 * s, roof_base + 1.05 * s, 0.05 * s), 0.3)
	top.rotation.z = 0.32
	_cyl(top, Vector3(0.0, 0.62 * s, 0.0), 0.04, 1.15 * s, 1.25 * s, roof * 0.92, Vector3.ZERO, 7)
	_ball(top, Vector3(0.05 * s, 1.30 * s, 0.0), Vector3(0.11, 0.11, 0.11) * s, _p("gold"))
	# 屋顶补丁
	_box(body, Vector3(0.75 * s, roof_base + 0.48 * s, 0.95 * s), Vector3(0.60 * s, 0.34 * s, 0.05), _p("roof_b"), Vector3(-0.45, 0.1, 0.15))
	# 烟囱（歪）
	_limb(body, Vector3(0.85 * s, roof_base + 0.42 * s, -0.45 * s), Vector3(1.15 * s, roof_base + 1.35 * s, -0.55 * s), 0.20 * s, 0.16 * s, _p("stone") * 0.68, 8)
	_cyl(body, Vector3(1.15 * s, roof_base + 1.38 * s, -0.55 * s), 0.24 * s, 0.17 * s, 0.12 * s, _p("stone_dk"), Vector3.ZERO, 8)
	for i in 3:
		var sm := _ball(body, Vector3(1.25 * s + 0.12 * float(i), roof_base + (1.65 + 0.42 * float(i)) * s, -0.55 * s),
			Vector3(0.24, 0.20, 0.24) * s * (1.0 - 0.14 * float(i)), Color(0.48, 0.42, 0.56), Vector3.ZERO, {"ink": 0.25})
		_add_float(sm, 0.10, 0.7 + 0.2 * float(i), 0.0)
	# 绿光窗与歪门
	_k_window(body, Vector3(-0.72 * s, 0.56 * s + wall_h * 0.56, d * 0.5 + 0.02), 0.58 * s, 0.70 * s, wood_dk)
	_box(body, Vector3(0.82 * s, 0.56 * s + 0.72 * s, d * 0.5 + 0.02), Vector3(0.62 * s, 1.38 * s, 0.08), wood_dk, Vector3(0.0, 0.0, 0.06))
	_ball(body, Vector3(0.68 * s, 0.56 * s + 0.70 * s, d * 0.5 + 0.09), Vector3(0.05, 0.05, 0.04), _p("gold"))
	# 门廊柱与吊灯
	_cyl(body, Vector3(-1.2 * s, 1.20 * s, d * 0.5 + 0.55 * s), 0.07 * s, 0.09 * s, 2.25 * s, wood, Vector3.ZERO, 7)
	_cyl(body, Vector3(1.45 * s, 1.05 * s, d * 0.5 + 0.35 * s), 0.06 * s, 0.08 * s, 1.95 * s, wood, Vector3.ZERO, 7)
	_limb(body, Vector3(-1.2 * s, 2.25 * s, d * 0.5 + 0.55 * s), Vector3(1.45 * s, 2.05 * s, d * 0.5 + 0.35 * s), 0.06 * s, 0.06 * s, wood_dk, 6)
	_limb(body, Vector3(-0.15 * s, 2.16 * s, d * 0.5 + 0.50 * s), Vector3(-0.15 * s, 1.88 * s, d * 0.5 + 0.50 * s), 0.02 * s, 0.02 * s, _p("iron"), 5)
	_ball_glow(body, Vector3(-0.15 * s, 1.72 * s, d * 0.5 + 0.50 * s), Vector3(0.16, 0.20, 0.16) * s, Color(0.58, 1.0, 0.60), 1.5)
	_torus(body, Vector3(-0.15 * s, 1.72 * s, d * 0.5 + 0.50 * s), 0.14 * s, 0.20 * s, _p("iron"), Vector3.ZERO, Vector3.ONE, {"rings": 12})
	_omni(body, Vector3(0.0, 1.95 * s, d * 0.5 + 0.9 * s), Color(0.60, 1.0, 0.62), 1.7, 6.5)
	# 屋前药草盆栽
	_cyl(body, Vector3(-1.62 * s, 0.28 * s, d * 0.5 + 0.25 * s), 0.26 * s, 0.20 * s, 0.44 * s, _p("stone_dk") * 1.25, Vector3.ZERO, 8)
	_ball(body, Vector3(-1.62 * s, 0.62 * s, d * 0.5 + 0.25 * s), Vector3(0.30, 0.30, 0.30) * s, _p("leaf"))
	for i in 3:
		_ball(body, Vector3((-1.78 + 0.16 * float(i)) * s, 0.86 * s, (d * 0.5 + 0.25 + 0.05 * float(i % 2)) * s), Vector3(0.07, 0.07, 0.07) * s, _p("accent"))


func _w_tree(pos: Vector3, height: float, trunk_r: float) -> void:
	var g := _grp(self, pos, _rng.randf() * TAU)
	var wood: Color = _p("wood") * 1.06
	var dk: Color = _p("wood_dk")
	# 弯曲主干
	var p0: Vector3 = Vector3.ZERO
	var p1: Vector3 = Vector3(0.25, height * 0.38, 0.08)
	var p2: Vector3 = Vector3(-0.22, height * 0.68, -0.10)
	var p3: Vector3 = Vector3(0.12, height * 0.94, 0.05)
	_limb(g, p0, p1, trunk_r, trunk_r * 0.72, wood, 9)
	_limb(g, p1, p2, trunk_r * 0.72, trunk_r * 0.46, wood, 8)
	_limb(g, p2, p3, trunk_r * 0.46, trunk_r * 0.16, wood, 7)
	# 树根
	for i in 4:
		var a: float = float(i) * TAU / 4.0 + 0.4
		_limb(g, Vector3(cos(a) * trunk_r * 1.45, 0.06, sin(a) * trunk_r * 1.45), Vector3(cos(a) * trunk_r * 0.55, 0.75, sin(a) * trunk_r * 0.55), 0.16, 0.20, dk, 6)
	# 枝杈
	var branches: Array = [
		[p1, Vector3(p1.x + 1.25, p1.y + 0.65, p1.z + 0.25), Vector3(p1.x + 1.9, p1.y + 1.25, p1.z + 0.1)],
		[p2, Vector3(p2.x - 1.3, p2.y + 0.55, p2.z + 0.2), Vector3(p2.x - 1.85, p2.y + 1.05, p2.z + 0.45)],
		[p2, Vector3(p2.x + 1.15, p2.y + 0.62, p2.z - 0.35), Vector3(p2.x + 1.75, p2.y + 1.15, p2.z - 0.65)],
		[p3, Vector3(p3.x - 0.55, p3.y + 0.42, p3.z + 0.12), Vector3(p3.x - 0.95, p3.y + 0.78, p3.z + 0.28)],
	]
	for b in branches:
		var pa: Vector3 = b[0]
		var pb: Vector3 = b[1]
		var pc: Vector3 = b[2]
		_limb(g, pa, pb, trunk_r * 0.36, trunk_r * 0.20, wood, 7)
		_limb(g, pb, pc, trunk_r * 0.20, trunk_r * 0.05, wood, 6)
	# 挂着的鬼灯
	for i in 3:
		var lp: Vector3 = Vector3(0.7 * float(i - 1), height * 0.74 - 0.30 * float(i), 0.35 * float(i % 2))
		_limb(g, lp + Vector3(0.0, 0.35, 0.0), lp, 0.018, 0.018, dk, 4, {"ink": 0.4})
		_ball_glow(g, lp, Vector3(0.13, 0.17, 0.13), _p("glow"), 1.6)
	# 树干发光菌
	for i in 3:
		_ball_glow(g, Vector3(0.28 * float(i % 2) + 0.1, height * 0.24 + 0.28 * float(i), 0.30), Vector3(0.08, 0.05, 0.08), Color(0.56, 0.95, 0.55), 1.0)


func _w_cauldron(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var iron: Color = _p("iron") * 1.08
	# 石圈火塘
	for i in 7:
		var a: float = float(i) * TAU / 7.0
		_box(g, Vector3(cos(a) * 1.18, 0.20, sin(a) * 1.18), Vector3(0.52, 0.40, 0.46), _p("stone") * 0.70, Vector3(0.0, -a, 0.0), {"ink": 0.6})
	# 锅体
	_ball(g, Vector3(0.0, 0.88, 0.0), Vector3(1.02, 0.78, 1.02), iron, Vector3.ZERO, {"segs": 16})
	_cyl(g, Vector3(0.0, 1.48, 0.0), 1.04, 0.94, 0.20, _p("iron_hi") * 0.72, Vector3.ZERO, 16)
	_cyl(g, Vector3(0.0, 1.54, 0.0), 0.86, 0.86, 0.07, Color(0.16, 0.50, 0.24), Vector3.ZERO, 16, {"glow": 0.8, "ink": 0.1})
	# 锅沿与三脚
	for i in 3:
		var a2: float = float(i) * TAU / 3.0 + 0.5
		_limb(g, Vector3(cos(a2) * 0.72, 0.60, sin(a2) * 0.72), Vector3(cos(a2) * 0.84, 0.06, sin(a2) * 0.84), 0.09, 0.11, iron, 6)
	# 沸腾气泡
	for i in 5:
		var bp: Vector3 = Vector3(_rng.randf_range(-0.55, 0.55), 1.58 + _rng.randf_range(0.0, 0.16), _rng.randf_range(-0.5, 0.5))
		var b := _ball_glow(g, bp, Vector3(0.11, 0.09, 0.11) * (0.7 + _rng.randf() * 0.7), Color(0.44, 0.86, 0.38), 1.05)
		_add_float(b, 0.10, 1.6 + _rng.randf(), 0.0)
	# 搅勺
	_limb(g, Vector3(0.86, 1.15, 0.30), Vector3(0.32, 2.10, 0.12), 0.04, 0.035, _p("wood_hi"), 6)
	# 蒸汽光雾
	for i in 3:
		var st := _ball(g, Vector3(-0.3 + 0.3 * float(i), 1.86 + 0.24 * float(i), 0.1), Vector3(0.34, 0.24, 0.34) * (1.0 - 0.15 * float(i)), Color(0.34, 0.64, 0.44), Vector3.ZERO, {"ink": 0.25})
		_add_float(st, 0.12, 0.7 + 0.2 * float(i), 0.0)
	_omni(g, Vector3(0.0, 2.2, 0.3), Color(0.42, 1.0, 0.52), 0.8, 4.6)


func _w_crystals(pos: Vector3, s: float, col: Color) -> void:
	var g := _grp(self, pos, _rng.randf() * TAU)
	var base_col: Color = col * 0.72
	var hi_col: Color = col.lerp(Color.WHITE, 0.35)
	# 基岩
	_ball(g, Vector3(0.0, 0.16, 0.0), Vector3(0.86, 0.28, 0.78) * s, _p("stone_dk") * 1.10, Vector3.ZERO, {"segs": 10})
	var specs: Array = [
		[Vector3(0.0, 1.0, 0.0), 0.34, 1.8, Vector3(0.0, 0.0, 0.04)],
		[Vector3(-0.52, 0.66, 0.18), 0.25, 1.25, Vector3(0.0, 0.0, 0.42)],
		[Vector3(0.48, 0.72, -0.10), 0.27, 1.36, Vector3(0.0, 0.0, -0.36)],
		[Vector3(0.10, 0.56, 0.52), 0.21, 1.0, Vector3(0.44, 0.0, 0.08)],
		[Vector3(-0.18, 0.50, -0.48), 0.19, 0.88, Vector3(-0.38, 0.0, 0.12)],
	]
	for sp in specs:
		var p: Vector3 = sp[0] * s
		var r: float = float(sp[1]) * s
		var h: float = float(sp[2]) * s
		var rt: Vector3 = sp[3]
		_cyl(g, p, r * 0.18, r, h, base_col, rt, 6)
		_cyl(g, p + Vector3(0.0, h * 0.10, 0.0), r * 0.06, r * 0.44, h * 0.56, hi_col, rt, 6, {"glow": 0.55, "ink": 0.35})
		_ball_glow(g, p + Vector3(0.0, h * 0.36, 0.0), Vector3(r * 0.22, h * 0.18, r * 0.22), col, 1.0)
	_omni(g, Vector3(0.0, 1.2 * s, 0.4), col, 1.1, 5.0)


func _w_mushrooms(pos: Vector3, s: float) -> void:
	var g := _grp(self, pos, 0.0)
	for i in 4:
		var off := Vector3(float(i - 1) * 0.26, 0.0, _rng.randf_range(-0.18, 0.18)) * s
		var h: float = (0.30 + 0.12 * float(i % 2)) * s
		_cyl(g, off + Vector3(0.0, h * 0.5, 0.0), 0.05 * s, 0.07 * s, h, Color(0.78, 0.74, 0.70), Vector3.ZERO, 7)
		_ball(g, off + Vector3(0.0, h + 0.02 * s, 0.0), Vector3(0.21, 0.12, 0.21) * s, Color(0.78, 0.34, 0.42) if i % 2 == 0 else Color(0.50, 0.34, 0.72))
		for j in 3:
			var a: float = float(j) * TAU / 3.0
			_ball(g, off + Vector3(cos(a) * 0.10, h + 0.10 * s, sin(a) * 0.10) * s, Vector3(0.045, 0.03, 0.045) * s, Color(0.92, 0.88, 0.96), Vector3.ZERO, {"segs": 6})


func _w_candles(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	# 歪蜡烛台
	_cyl(g, Vector3(0.0, 0.05, 0.0), 0.22, 0.26, 0.10, _p("stone_dk") * 1.2, Vector3.ZERO, 8)
	_cyl(g, Vector3(0.0, 0.42, 0.0), 0.04, 0.06, 0.66, _p("iron"), Vector3.ZERO, 6)
	for i in 3:
		var ang: float = float(i) * TAU / 3.0 + 0.4
		var p := Vector3(cos(ang) * 0.24, 0.74 + 0.08 * float(i % 2), sin(ang) * 0.24)
		_limb(g, Vector3(0.0, 0.68, 0.0), p, 0.03, 0.025, _p("iron"), 5)
		_cyl(g, p + Vector3(0.0, 0.10, 0.0), 0.055, 0.065, 0.26, Color(0.86, 0.82, 0.70), Vector3.ZERO, 7)
		_ball_glow(g, p + Vector3(0.0, 0.28, 0.0), Vector3(0.055, 0.09, 0.055), Color(1.0, 0.72, 0.34), 2.2)
	_omni(g, Vector3(0.0, 1.15, 0.0), Color(1.0, 0.68, 0.38), 0.9, 4.0)


func _w_fence(a: Vector3, b: Vector3, posts: int) -> void:
	var rail: Color = _p("wood_dk") * 1.15
	for i in posts:
		var t: float = float(i) / float(maxi(posts - 1, 1))
		var p: Vector3 = a.lerp(b, t)
		var tilt: float = 0.12 * sin(float(i) * 2.1)
		_limb(self, p, p + Vector3(tilt, 1.15 + 0.16 * sin(float(i) * 1.3), 0.05), 0.075, 0.06, rail, 7)
		if i < posts - 1:
			var t2: float = float(i + 1) / float(maxi(posts - 1, 1))
			var q: Vector3 = a.lerp(b, t2) + Vector3(0.0, 0.76, 0.0)
			_limb(self, p + Vector3(0.0, 0.74, 0.0), q, 0.045, 0.045, rail, 5)
			_limb(self, p + Vector3(0.0, 0.32, 0.0), a.lerp(b, t2) + Vector3(0.0, 0.34, 0.0), 0.04, 0.04, rail, 5)


# ================================================================ 4 魔王城

func _build_demon() -> void:
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi")
	var iron: Color = _p("iron")
	var glow: Color = _p("glow")
	var gold: Color = _p("gold")
	# 后墙：黑曜石城垛
	for side in [-1.0, 1.0]:
		_box(self, Vector3(side * 9.6, 1.95, -9.2), Vector3(8.6, 3.9, 1.05), stone * 0.70)
		_box(self, Vector3(side * 9.6, 0.42, -9.2), Vector3(8.8, 0.84, 1.28), dk * 1.10)
		_box(self, Vector3(side * 9.6, 3.98, -9.2), Vector3(8.8, 0.22, 1.20), hi * 0.54)
		for i in 6:
			var bx: float = side * (5.75 + float(i) * 1.50)
			var bh: float = 0.62 + 0.26 * float((i + 1) % 2)
			_box(self, Vector3(bx, 4.1 + bh * 0.5, -9.2), Vector3(0.74, bh, 0.95), stone * 0.76)
			_cone(self, Vector3(bx, 4.1 + bh + 0.27, -9.2), 0.40, 0.56, dk * 1.14, Vector3.ZERO, 4)
	# 中央黑曜石魔门（在传送门后方）
	_box(self, Vector3(0.0, 2.75, -9.0), Vector3(4.4, 5.5, 1.3), dk * 1.16)
	for sx in [-1.0, 1.0]:
		_box(self, Vector3(sx * 2.42, 2.5, -8.85), Vector3(0.72, 5.0, 1.42), stone * 0.72)
		_cyl(self, Vector3(sx * 2.42, 5.10, -8.85), 0.0, 0.46, 1.55, dk * 1.10, Vector3.ZERO, 6)
		_ball_glow(self, Vector3(sx * 2.42, 3.36, -8.10), Vector3(0.15, 0.15, 0.08), glow, 2.0)
	_box(self, Vector3(0.0, 5.55, -9.0), Vector3(5.4, 0.38, 1.5), stone * 0.64)
	for i in 5:
		_cone(self, Vector3(float(i - 2) * 0.86, 5.98, -9.0), 0.32, 0.72 + 0.2 * float(i % 2), dk * 1.12, Vector3.ZERO, 4)
	# 两侧尖塔
	for side in [-1.0, 1.0]:
		_m_tower(Vector3(side * 4.85, 0.0, -8.7))
	# 暗黑石柱
	for side in [-1.0, 1.0]:
		for zz in [-1.6, 2.4]:
			_m_pillar(Vector3(side * 11.7, 0.0, zz))
	# 黑曜石魔像（右后）
	_m_statue(Vector3(9.5, 0.0, -3.7))
	# 献祭火坛（左后）
	_m_altar(Vector3(-10.1, 0.0, -3.4))
	# 高脚火盆
	for bp in [Vector3(-8.2, 0.0, -0.2), Vector3(8.2, 0.0, -0.2), Vector3(-12.8, 0.0, 5.9), Vector3(12.8, 0.0, 5.9)]:
		_m_brazier(bp)
	# 挂旗
	for side in [-1.0, 1.0]:
		_banner(self, Vector3(side * 7.2, 3.80, -8.55), 0.0, 1.0, 1.95, _p("cloth"), gold)
	# 锁链（两塔到中门）
	for side in [-1.0, 1.0]:
		_rope_chain(Vector3(side * 3.3, 4.25, -8.1), Vector3(side * 1.2, 4.95, -8.4), 0.32, 7)
	# 碎骨与残破兵器
	_m_bones(Vector3(-8.9, 0.0, 4.6), 0.9)
	_m_bones(Vector3(8.6, 0.0, 4.8), 0.9)
	_m_bones(Vector3(-12.4, 0.0, 0.8), 0.8)
	_m_broken_sword(Vector3(9.9, 0.0, 2.2), 0.2)
	_m_broken_sword(Vector3(-10.3, 0.0, 2.0), -0.25)
	# 暗红余烬光点
	for i in 12:
		var em := _ball_glow(self, Vector3(_rng.randf_range(-12.0, 12.0), _rng.randf_range(0.4, 2.6), _rng.randf_range(-5.5, 5.5)),
			Vector3(0.05, 0.05, 0.05), Color(1.0, 0.42, 0.16), 2.0)
		_add_float(em, 0.16, 0.8 + _rng.randf() * 0.8, 0.0)
	_omni(self, Vector3(-9.6, 2.2, -1.0), Color(1.0, 0.40, 0.18), 1.4, 7.5)
	_omni(self, Vector3(9.6, 2.4, -1.2), Color(1.0, 0.36, 0.16), 1.2, 7.0)


func _m_tower(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi")
	var glow: Color = _p("glow")
	_cyl(g, Vector3(0.0, 0.42, 0.0), 1.68, 1.82, 0.84, dk * 1.08, Vector3.ZERO, 8)
	_cyl(g, Vector3(0.0, 1.48, 0.0), 1.38, 1.56, 1.30, stone * 0.72, Vector3.ZERO, 8)
	_cyl(g, Vector3(0.0, 2.88, 0.0), 1.26, 1.40, 1.52, stone * 0.80, Vector3.ZERO, 8)
	_cyl(g, Vector3(0.0, 3.68, 0.0), 1.50, 1.32, 0.22, hi * 0.56, Vector3.ZERO, 8)
	for i in 6:
		var a: float = float(i) * TAU / 6.0
		_cyl(g, Vector3(cos(a) * 1.34, 3.94, sin(a) * 1.34), 0.48, 0.26, 0.66, dk * 1.12, Vector3(0.0, -a, 0.2), 4)
	_cone(g, Vector3(0.0, 4.72, 0.0), 1.34, 1.56, _p("roof") * 1.05, Vector3.ZERO, 8)
	# 巨型弯角
	for sx in [-1.0, 1.0]:
		_limb(g, Vector3(sx * 0.84, 3.40, 0.25), Vector3(sx * 1.44, 3.74, 0.36), 0.17, 0.12, dk * 1.12, 8)
		_limb(g, Vector3(sx * 1.44, 3.74, 0.36), Vector3(sx * 1.66, 4.32, 0.42), 0.12, 0.08, hi * 0.62, 7)
		_limb(g, Vector3(sx * 1.66, 4.32, 0.42), Vector3(sx * 1.42, 4.62, 0.42), 0.08, 0.02, hi * 0.72, 7)
	# 符文血窗
	_box(g, Vector3(0.0, 2.62, 1.34), Vector3(0.30, 0.86, 0.10), dk * 0.60, Vector3(0.0, 0.0, 0.0))
	_box(g, Vector3(0.0, 2.62, 1.39), Vector3(0.14, 0.56, 0.06), glow, Vector3.ZERO, {"glow": 2.0, "ink": 0.15})
	_box(g, Vector3(0.0, 2.62, 1.40), Vector3(0.34, 0.08, 0.05), glow, Vector3.ZERO, {"glow": 1.8, "ink": 0.15})
	_omni(g, Vector3(0.0, 2.6, 2.1), glow, 1.0, 4.6)


func _m_pillar(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	_box(g, Vector3(0.0, 0.28, 0.0), Vector3(1.42, 0.56, 1.42), dk * 1.10)
	_box(g, Vector3(0.0, 0.64, 0.0), Vector3(1.16, 0.18, 1.16), stone * 0.70)
	_cyl(g, Vector3(0.0, 1.92, 0.0), 0.44, 0.56, 2.40, stone * 0.78, Vector3.ZERO, 8)
	_cyl(g, Vector3(0.0, 1.46, 0.0), 0.537, 0.537, 0.10, dk * 1.12, Vector3.ZERO, 8, {"ink": 0.5})
	_box(g, Vector3(0.0, 3.26, 0.0), Vector3(1.10, 0.26, 1.10), stone * 0.66)
	# 柱顶四尖刺
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cone(g, Vector3(sx * 0.42, 3.66, sz * 0.42), 0.18, 0.62, dk * 1.10, Vector3.ZERO, 4)
	# 符文
	_box(g, Vector3(0.0, 2.16, 0.52), Vector3(0.14, 0.34, 0.05), _p("glow"), Vector3.ZERO, {"glow": 1.5, "ink": 0.15})
	_box(g, Vector3(0.0, 1.56, 0.52), Vector3(0.28, 0.08, 0.05), _p("glow"), Vector3.ZERO, {"glow": 1.5, "ink": 0.15})


func _m_statue(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var stone: Color = _p("stone") * 0.62
	var dk: Color = _p("stone_dk") * 1.18
	var hi: Color = _p("stone_hi") * 0.60
	var glow: Color = _p("glow")
	# 基座
	_box(g, Vector3(0.0, 0.28, 0.0), Vector3(2.5, 0.56, 2.1), dk)
	_box(g, Vector3(0.0, 0.76, 0.0), Vector3(2.1, 0.44, 1.75), stone)
	_box(g, Vector3(0.0, 1.10, 0.0), Vector3(2.3, 0.22, 1.95), hi)
	for i in 4:
		var sx: float = -1.0 if i % 2 == 0 else 1.0
		var sz: float = -1.0 if i < 2 else 1.0
		_cone(g, Vector3(sx * 1.18, 1.72, sz * 0.96), 0.20, 0.70, dk, Vector3.ZERO, 4)
	# 双腿
	for sx in [-1.0, 1.0]:
		_limb(g, Vector3(sx * 0.44, 1.22, 0.10), Vector3(sx * 0.48, 2.16, 0.06), 0.38, 0.42, stone, 8)
		_box(g, Vector3(sx * 0.48, 1.30, 0.26), Vector3(0.56, 0.38, 0.86), hi)
		_ball(g, Vector3(sx * 0.48, 2.12, 0.44), Vector3(0.36, 0.34, 0.32), dk)
		_cone(g, Vector3(sx * 0.48, 2.16, 0.74), 0.20, 0.46, dk, Vector3(1.35, 0.0, 0.0), 5)
	# 腰甲与胸甲
	_cyl(g, Vector3(0.0, 2.32, 0.0), 0.78, 0.66, 0.46, dk, Vector3.ZERO, 10)
	_ball(g, Vector3(0.0, 3.02, 0.0), Vector3(1.02, 0.74, 0.64), stone, Vector3.ZERO, {"segs": 12})
	_box(g, Vector3(0.0, 3.18, 0.52), Vector3(0.86, 0.56, 0.24), hi, Vector3(-0.08, 0.0, 0.0))
	# 胸口熔核
	_torus(g, Vector3(0.0, 3.08, 0.68), 0.18, 0.34, dk, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 12})
	_ball_glow(g, Vector3(0.0, 3.08, 0.72), Vector3(0.16, 0.18, 0.12), glow, 2.0)
	# 肩甲（大尖刺）
	for sx in [-1.0, 1.0]:
		_ball(g, Vector3(sx * 1.08, 3.42, 0.0), Vector3(0.60, 0.40, 0.58), hi)
		_cone(g, Vector3(sx * 1.32, 3.84, -0.02), 0.26, 0.86, dk, Vector3(0.0, 0.0, -sx * 0.42), 5)
		_cone(g, Vector3(sx * 1.54, 3.62, 0.02), 0.18, 0.56, dk, Vector3(0.0, 0.0, -sx * 0.95), 5)
		# 手臂：左手按巨剑，右手握拳
		if sx < 0.0:
			_limb(g, Vector3(-1.08, 3.26, 0.0), Vector3(-1.34, 2.50, 0.42), 0.28, 0.24, stone, 8)
			_limb(g, Vector3(-1.34, 2.50, 0.42), Vector3(-1.28, 2.06, 0.94), 0.23, 0.20, dk, 8)
			_ball(g, Vector3(-1.26, 2.02, 1.00), Vector3(0.24, 0.24, 0.24), hi)
		else:
			_limb(g, Vector3(1.08, 3.26, 0.0), Vector3(1.42, 2.62, 0.16), 0.28, 0.24, stone, 8)
			_limb(g, Vector3(1.42, 2.62, 0.16), Vector3(1.50, 2.20, 0.56), 0.23, 0.20, dk, 8)
			_ball(g, Vector3(1.52, 2.18, 0.62), Vector3(0.24, 0.24, 0.24), hi)
	# 头盔与双角
	_cyl(g, Vector3(0.0, 3.68, 0.0), 0.24, 0.28, 0.30, dk, Vector3.ZERO, 8)
	_ball(g, Vector3(0.0, 3.96, 0.04), Vector3(0.44, 0.46, 0.46), hi, Vector3.ZERO, {"segs": 12})
	_box(g, Vector3(0.0, 3.90, 0.36), Vector3(0.58, 0.40, 0.34), stone)
	_box(g, Vector3(0.0, 3.78, 0.54), Vector3(0.36, 0.14, 0.06), dk)
	for sx in [-1.0, 1.0]:
		_ball_glow(g, Vector3(sx * 0.16, 3.92, 0.55), Vector3(0.055, 0.045, 0.04), glow, 2.4)
		_limb(g, Vector3(sx * 0.36, 4.10, 0.0), Vector3(sx * 0.66, 4.42, -0.12), 0.12, 0.085, dk, 7)
		_limb(g, Vector3(sx * 0.66, 4.42, -0.12), Vector3(sx * 0.70, 4.94, -0.20), 0.085, 0.055, hi, 7)
		_limb(g, Vector3(sx * 0.70, 4.94, -0.20), Vector3(sx * 0.50, 5.30, -0.22), 0.055, 0.015, hi, 6)
	# 巨剑（插在左脚前）
	_limb(g, Vector3(-1.12, 2.52, 0.74), Vector3(-1.10, 1.18, 0.96), 0.10, 0.14, _p("iron_hi") * 0.92, 4)
	_box(g, Vector3(-1.19, 1.12, 0.98), Vector3(0.18, 1.88, 0.46), _p("iron_hi") * 0.86, Vector3(0.16, 0.0, 0.06))
	_box(g, Vector3(-1.16, 2.14, 0.84), Vector3(0.74, 0.16, 0.22), dk)
	_cyl(g, Vector3(-1.15, 2.50, 0.78), 0.085, 0.085, 0.66, dk, Vector3(-0.14, 0.0, 0.06), 8)
	_ball_glow(g, Vector3(-1.15, 2.86, 0.72), Vector3(0.12, 0.12, 0.12), glow, 2.0)
	# 披风
	_box(g, Vector3(0.0, 2.80, -0.62), Vector3(1.42, 2.30, 0.10), _p("cloth"), Vector3(0.10, 0.0, 0.0))
	_omni(g, Vector3(0.0, 3.2, 1.6), glow, 1.3, 6.5)


func _m_altar(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var dk: Color = _p("stone_dk") * 1.14
	var stone: Color = _p("stone") * 0.72
	var iron: Color = _p("iron")
	var glow: Color = _p("glow")
	# 三层黑曜石祭台
	_box(g, Vector3(0.0, 0.20, 0.0), Vector3(3.5, 0.40, 2.5), dk)
	_box(g, Vector3(0.0, 0.54, 0.0), Vector3(2.9, 0.34, 2.0), stone)
	_box(g, Vector3(0.0, 0.86, 0.0), Vector3(2.2, 0.34, 1.5), stone * 0.86)
	# 四角弯角柱
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_cone(g, Vector3(sx * 1.28, 0.95, sz * 0.86), 0.24, 0.86, dk, Vector3(sx * -0.12, 0.0, sx * 0.16), 5)
			_ball_glow(g, Vector3(sx * 1.38, 1.05, sz * 0.93), Vector3(0.07, 0.07, 0.07), glow, 2.0)
	# 祭台正面的锁链和符文
	for i in 4:
		_box(g, Vector3(-0.72 + 0.48 * float(i), 0.54, 1.02), Vector3(0.22, 0.10, 0.05), glow, Vector3(0.0, 0.0, 0.3 - 0.2 * float(i)), {"glow": 1.6, "ink": 0.15})
	# 中央大火盆
	_cyl(g, Vector3(0.0, 1.20, 0.0), 0.78, 0.92, 0.40, dk * 1.05, Vector3.ZERO, 12)
	_cyl(g, Vector3(0.0, 1.42, 0.0), 0.94, 0.74, 0.18, iron * 1.15, Vector3.ZERO, 12)
	for i in 6:
		var a: float = float(i) * TAU / 6.0
		_cone(g, Vector3(cos(a) * 0.86, 1.64, sin(a) * 0.86), 0.15, 0.52, dk, Vector3(0.0, 0.0, 0.16), 4)
	_flame(g, Vector3(0.0, 1.46, 0.0), 1.45, glow)
	_omni(g, Vector3(0.0, 1.9, 0.6), glow, 2.4, 7.5)
	# 漂浮的暗红符文石
	for i in 3:
		var ang: float = float(i) * TAU / 3.0 + 0.4
		var st := _grp(g, Vector3(cos(ang) * 1.36, 1.72, sin(ang) * 1.20), -ang)
		_box(st, Vector3.ZERO, Vector3(0.16, 0.42, 0.16), dk * 1.06, Vector3(0.25 * float(i), 0.0, 0.3), {"ink": 0.55})
		_box(st, Vector3(0.0, 0.0, 0.09), Vector3(0.06, 0.24, 0.03), glow, Vector3.ZERO, {"glow": 2.0, "ink": 0.1})
		_add_float(st, 0.12, 1.1 + 0.2 * float(i), 0.35)


func _m_brazier(pos: Vector3) -> void:
	var g := _grp(self, pos, 0.0)
	var iron: Color = _p("iron") * 1.15
	var dk: Color = _p("stone_dk") * 1.12
	_cyl(g, Vector3(0.0, 0.16, 0.0), 0.42, 0.50, 0.32, dk, Vector3.ZERO, 8)
	_cyl(g, Vector3(0.0, 0.74, 0.0), 0.10, 0.18, 1.0, iron, Vector3.ZERO, 8)
	_ball(g, Vector3(0.0, 0.62, 0.0), Vector3(0.24, 0.18, 0.24), dk, Vector3.ZERO, {"segs": 8})
	_cyl(g, Vector3(0.0, 1.34, 0.0), 0.58, 0.36, 0.34, iron, Vector3.ZERO, 10)
	_cyl(g, Vector3(0.0, 1.48, 0.0), 0.62, 0.58, 0.10, _p("iron_hi") * 0.9, Vector3.ZERO, 10)
	for i in 4:
		var a: float = float(i) * TAU / 4.0 + 0.4
		_cone(g, Vector3(cos(a) * 0.54, 1.72, sin(a) * 0.54), 0.11, 0.40, dk, Vector3(0.0, 0.0, 0.2), 4)
	_flame(g, Vector3(0.0, 1.48, 0.0), 1.25, _p("glow"))
	_omni(g, Vector3(0.0, 1.95, 0.0), _p("glow"), 1.8, 6.8)


func _m_bones(pos: Vector3, s: float) -> void:
	var g := _grp(self, pos, _rng.randf() * TAU)
	var bone: Color = Color(0.74, 0.68, 0.58)
	# 头骨
	_ball(g, Vector3(0.0, 0.22 * s, 0.0), Vector3(0.24, 0.22, 0.26) * s, bone)
	_box(g, Vector3(0.0, 0.10 * s, 0.20 * s), Vector3(0.22, 0.16, 0.20) * s, bone * 0.94)
	_box(g, Vector3(-0.09 * s, 0.24 * s, 0.22 * s), Vector3(0.09, 0.09, 0.06) * s, Color(0.08, 0.06, 0.07))
	_box(g, Vector3(0.09 * s, 0.24 * s, 0.22 * s), Vector3(0.09, 0.09, 0.06) * s, Color(0.08, 0.06, 0.07))
	# 散落骨头
	for i in 4:
		var a: float = float(i) * 1.3 + 0.3
		_limb(g, Vector3(cos(a) * 0.42, 0.07, sin(a) * 0.42) * s, Vector3(cos(a + 0.7) * 0.78, 0.08, sin(a + 0.7) * 0.78) * s, 0.055 * s, 0.04 * s, bone * 0.95, 6)
		_ball(g, Vector3(cos(a) * 0.42, 0.07, sin(a) * 0.42) * s, Vector3(0.08, 0.08, 0.08) * s, bone, Vector3.ZERO, {"segs": 6})
		_ball(g, Vector3(cos(a + 0.7) * 0.78, 0.08, sin(a + 0.7) * 0.78) * s, Vector3(0.075, 0.075, 0.075) * s, bone, Vector3.ZERO, {"segs": 6})


func _m_broken_sword(pos: Vector3, tilt: float) -> void:
	var g := _grp(self, pos, 0.0)
	var iron: Color = _p("iron_hi") * 0.86
	var dk: Color = _p("iron") * 0.86
	_limb(g, Vector3(0.0, 0.0, 0.0), Vector3(tilt, 1.15, 0.12), 0.07, 0.06, iron, 4)
	_box(g, Vector3(tilt * 0.42, 1.12, 0.08), Vector3(0.56, 0.10, 0.12), dk, Vector3(0.0, 0.0, tilt * 0.5))
	_cyl(g, Vector3(tilt * 0.36, 0.84, 0.06), 0.045, 0.045, 0.46, dk, Vector3(0.0, 0.0, tilt * 0.5), 6)
	_ball(g, Vector3(tilt * 0.22, 0.64, 0.04), Vector3(0.08, 0.08, 0.08), _p("gold") * 0.8)


func _rope_chain(a: Vector3, b: Vector3, sag: float, links: int) -> void:
	var col: Color = _p("iron") * 1.1
	var prev: Vector3 = a
	for i in range(1, links + 1):
		var t: float = float(i) / float(links)
		var p: Vector3 = a.lerp(b, t)
		p.y -= sin(t * PI) * sag
		_limb(self, prev, p, 0.035, 0.035, col, 5, {"ink": 0.4})
		if i % 2 == 0:
			var g := _grp(self, p, 0.0)
			_torus(g, Vector3.ZERO, 0.067, 0.13, col, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 10, "ring_segs": 5})
		prev = p


# ================================================================ 远征之门 / 传送石碑 / 武器祭坛

func make_portal(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "PortalVisual"
	root.position = pos + Vector3(0.0, 0.0, -0.45)
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi")
	var glow: Color = _p("glow")
	var accent: Color = _p("accent")
	var gold: Color = _p("gold")
	var iron: Color = _p("iron")
	# 台座
	_box(root, Vector3(0.0, 0.10, 0.0), Vector3(4.35, 0.20, 1.52), dk * 1.06)
	_box(root, Vector3(0.0, 0.25, 0.0), Vector3(3.90, 0.14, 1.24), stone * 0.80)
	_box(root, Vector3(0.0, 0.30, 0.72), Vector3(3.2, 0.12, 0.22), hi * 0.60, Vector3.ZERO, {"ink": 0.55})
	# 两侧门柱
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(sx * 1.50, 0.56, 0.0), Vector3(0.82, 0.46, 0.82), stone * 0.50)
		_box(root, Vector3(sx * 1.50, 1.44, 0.0), Vector3(0.60, 1.46, 0.64), stone * 0.62)
		_box(root, Vector3(sx * 1.50, 2.24, 0.0), Vector3(0.80, 0.22, 0.80), hi * 0.46)
		# 柱身凹槽与嵌饰
		_box(root, Vector3(sx * 1.50, 1.44, 0.33), Vector3(0.28, 0.86, 0.06), dk * 0.90, Vector3.ZERO, {"ink": 0.6})
		_box(root, Vector3(sx * 1.50, 1.56, 0.36), Vector3(0.10, 0.42, 0.04), glow, Vector3.ZERO, {"glow": 1.8, "ink": 0.1})
		_box(root, Vector3(sx * 1.50, 1.26, 0.36), Vector3(0.24, 0.07, 0.04), glow, Vector3.ZERO, {"glow": 1.8, "ink": 0.1})
	# 门环
	_torus(root, Vector3(0.0, 1.56, 0.0), 1.02, 1.66, stone * 0.56, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 30, "ring_segs": 10})
	# 环上拱石（上半圈楔形块 + 放射缝）
	for i in 11:
		var ang: float = lerp(-0.16, PI + 0.16, float(i) / 10.0)
		var px: float = cos(ang) * 1.34
		var py: float = 1.56 + sin(ang) * 1.34
		_box(root, Vector3(px, py, 0.16), Vector3(0.40, 0.24, 0.14), hi * 0.38 if i % 2 == 0 else stone * 0.42,
			Vector3(0.0, 0.0, ang + PI * 0.5), {"ink": 0.55})
	# 门洞暗幕 + 能量涡流面
	_box(root, Vector3(0.0, 1.42, -0.08), Vector3(2.10, 2.72, 0.12), Color(0.045, 0.050, 0.080), Vector3.ZERO, {"ink": 0.55, "shade": 0.4})
	var vortex_col: Color = accent.lerp(glow, 0.35)
	_cyl(root, Vector3(0.0, 1.46, 0.02), 0.98, 0.98, 0.06, vortex_col * 0.60, Vector3(PI * 0.5, 0.0, 0.0), 20, {"glow": 0.95, "ink": 0.12, "shade": 0.95})
	_torus(root, Vector3(0.0, 1.46, 0.06), 0.58, 0.68, glow, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 22, "ring_segs": 6, "glow": 1.2, "ink": 0.12})
	_torus(root, Vector3(0.0, 1.46, 0.09), 0.27, 0.35, glow.lerp(Color.WHITE, 0.25), Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 18, "ring_segs": 6, "glow": 1.4, "ink": 0.08})
	# 中心旋涡核心
	var core := _grp(root, Vector3(0.0, 1.46, 0.12), 0.0)
	_ball_glow(core, Vector3.ZERO, Vector3(0.14, 0.14, 0.08), glow.lerp(Color.WHITE, 0.30), 1.5)
	for i in 3:
		var a0: float = float(i) * TAU / 3.0
		var p1: Vector3 = Vector3(cos(a0) * 0.22, sin(a0) * 0.22, 0.02)
		var p2: Vector3 = Vector3(cos(a0 + 0.7) * 0.62, sin(a0 + 0.7) * 0.62, 0.01)
		_limb_glow(core, p1, p2, 0.028, 0.013, glow.lerp(Color.WHITE, 0.30), 1.4)
	# 拱顶六颗符文石
	for i in 6:
		var ang2: float = lerp(0.42, PI - 0.42, float(i) / 5.0)
		var gp: Vector3 = Vector3(cos(ang2) * 1.36, 1.56 + sin(ang2) * 1.36, 0.25)
		_box(root, gp, Vector3(0.16, 0.16, 0.07), glow, Vector3(0.0, 0.0, ang2 + PI * 0.25), {"glow": 2.0, "ink": 0.12})
	# 主题顶饰
	match theme_idx:
		0:
			_box(root, Vector3(0.0, 3.10, 0.10), Vector3(0.96, 0.40, 0.30), stone * 0.84)
			_box(root, Vector3(0.0, 3.11, 0.27), Vector3(0.62, 0.26, 0.08), _p("cloth"), Vector3.ZERO, {"ink": 0.5})
			_box(root, Vector3(0.0, 3.11, 0.32), Vector3(0.18, 0.18, 0.06), gold, Vector3(0.0, 0.0, PI * 0.25), {"ink": 0.3})
			for sx in [-1.0, 1.0]:
				_cyl(root, Vector3(sx * 1.50, 2.86, 0.0), 0.05, 0.11, 1.0, _p("wood_dk"), Vector3.ZERO, 6)
				_ball(root, Vector3(sx * 1.50, 3.38, 0.0), Vector3(0.10, 0.10, 0.10), gold)
				_banner(root, Vector3(sx * 1.72, 4.02, 0.04), 0.0, 0.90, 1.55, _p("cloth"), gold)
		1:
			for sx in [-1.0, 1.0]:
				_limb(root, Vector3(sx * 1.10, 2.92, 0.0), Vector3(sx * 1.55, 3.35, 0.04), 0.11, 0.08, _p("wood"), 7)
				_limb(root, Vector3(sx * 1.55, 3.35, 0.04), Vector3(sx * 1.62, 3.88, 0.12), 0.08, 0.035, _p("wood"), 6)
				_limb(root, Vector3(sx * 1.55, 3.35, 0.04), Vector3(sx * 1.98, 3.62, -0.02), 0.065, 0.025, _p("wood"), 6)
				_ball(root, Vector3(sx * 1.42, 3.20, 0.06), Vector3(0.16, 0.12, 0.16), _p("leaf_hi"), Vector3.ZERO, {"segs": 8})
				_limb(root, Vector3(sx * 1.18, 2.70, 0.34), Vector3(sx * 1.24, 2.05, 0.40), 0.025, 0.018, _p("leaf"), 5, {"ink": 0.4})
			_ball(root, Vector3(0.0, 3.24, 0.10), Vector3(0.26, 0.24, 0.20), _p("leaf_hi"), Vector3.ZERO, {"segs": 10})
			_ball_glow(root, Vector3(0.0, 3.52, 0.10), Vector3(0.11, 0.15, 0.11), glow, 1.8)
		2:
			_box(root, Vector3(0.0, 3.20, 0.12), Vector3(0.90, 0.56, 0.42), stone * 0.82)
			_box(root, Vector3(0.0, 3.21, 0.36), Vector3(0.30, 0.30, 0.08), gold, Vector3(0.0, 0.0, PI * 0.25), {"ink": 0.3})
			_box(root, Vector3(0.0, 3.21, 0.41), Vector3(0.11, 0.11, 0.05), glow, Vector3(0.0, 0.0, PI * 0.25), {"glow": 2.0, "ink": 0.1})
			for sx in [-1.0, 1.0]:
				_box(root, Vector3(sx * 1.50, 2.42, 0.0), Vector3(0.68, 0.14, 0.72), iron * 1.15, Vector3.ZERO, {"ink": 0.5})
				_box(root, Vector3(sx * 1.50, 3.56, 0.0), Vector3(0.58, 0.74, 0.12), iron * 1.05, Vector3.ZERO, {"ink": 0.5})
		3:
			_limb(root, Vector3(0.0, 3.12, 0.0), Vector3(0.22, 3.76, 0.06), 0.17, 0.08, _p("roof_b"), 7)
			_limb(root, Vector3(0.22, 3.76, 0.06), Vector3(-0.10, 4.14, 0.12), 0.08, 0.02, _p("roof_b"), 6)
			_ball_glow(root, Vector3(0.0, 3.16, 0.22), Vector3(0.16, 0.20, 0.12), glow, 2.0)
			for i in 3:
				var cx: float = float(i - 1) * 0.66
				_cyl(root, Vector3(cx * 1.5, 3.08 - absf(cx) * 0.10, 0.22), 0.045, 0.085, 0.34, Color(0.86, 0.82, 0.70), Vector3.ZERO, 7)
				_ball_glow(root, Vector3(cx * 1.5, 3.30 - absf(cx) * 0.10, 0.22), Vector3(0.06, 0.10, 0.06), Color(0.72, 0.42, 1.0), 2.2)
		_:
			for sx in [-1.0, 1.0]:
				_limb(root, Vector3(sx * 1.36, 2.72, 0.10), Vector3(sx * 1.72, 3.12, 0.16), 0.16, 0.12, dk * 1.15, 7)
				_limb(root, Vector3(sx * 1.72, 3.12, 0.16), Vector3(sx * 1.78, 3.72, 0.22), 0.12, 0.07, dk * 1.15, 7)
				_limb(root, Vector3(sx * 1.78, 3.72, 0.22), Vector3(sx * 1.48, 4.02, 0.26), 0.07, 0.02, hi * 0.62, 6)
			_box(root, Vector3(0.0, 3.18, 0.16), Vector3(0.62, 0.62, 0.26), dk * 1.12, Vector3(0.0, 0.0, PI * 0.25), {"ink": 0.55})
			_box(root, Vector3(0.0, 3.18, 0.30), Vector3(0.32, 0.32, 0.10), glow, Vector3(0.0, 0.0, PI * 0.25), {"glow": 2.0, "ink": 0.1})
	# 门前地砖符阵
	_torus(root, Vector3(0.0, 0.335, 1.02), 0.44, 0.52, glow, Vector3.ZERO, Vector3(1.0, 0.08, 1.0), {"glow": 1.6, "ink": 0.1, "rings": 20})
	# 两侧火盆柱
	for sx in [-1.0, 1.0]:
		_torch_post(root, Vector3(sx * 2.18, 0.0, 0.22), _p("wood_dk"), iron, glow, 0.95)
	# 漂浮光粒
	for i in 7:
		var a: float = float(i) * TAU / 7.0
		var sp := _ball_glow(root, Vector3(cos(a) * 1.18, 1.30 + 0.42 * sin(float(i) * 1.9), 0.36 + 0.10 * cos(float(i) * 2.3)),
			Vector3(0.065, 0.065, 0.065), glow.lerp(Color.WHITE, 0.25), 2.2)
		_add_float(sp, 0.16, 1.1 + 0.18 * float(i), 0.0)
	_omni(root, Vector3(0.0, 1.70, 1.25), vortex_col.lerp(Color.WHITE, 0.15), 1.7, 7.5)
	_omni(root, Vector3(0.0, 2.9, 0.8), glow, 0.8, 5.0)
	return root


func make_waystone(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "WayStoneVisual"
	root.position = pos
	var stone: Color = _p("stone") * 0.84
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi") * 0.80
	var glow: Color = _p("glow").lerp(Color(0.52, 0.82, 1.0), 0.62)
	var rune_col: Color = Color(0.42, 0.70, 1.0)
	var gold: Color = _p("gold")
	# 三层圆形石台
	_cyl(root, Vector3(0.0, 0.08, 0.0), 1.16, 1.28, 0.16, dk * 1.06, Vector3.ZERO, 12)
	_cyl(root, Vector3(0.0, 0.22, 0.0), 0.92, 1.06, 0.14, stone * 0.82, Vector3.ZERO, 12)
	_cyl(root, Vector3(0.0, 0.34, 0.0), 0.72, 0.86, 0.12, stone * 0.90, Vector3.ZERO, 12)
	# 台座四向小符石
	for i in 4:
		var a: float = float(i) * TAU / 4.0 + PI * 0.25
		_box(root, Vector3(cos(a) * 0.96, 0.30, sin(a) * 0.96), Vector3(0.24, 0.22, 0.24), hi * 0.62, Vector3(0.0, -a, 0.0), {"ink": 0.55})
		_box(root, Vector3(cos(a) * 1.10, 0.30, sin(a) * 1.10), Vector3(0.08, 0.10, 0.08), rune_col, Vector3(0.0, -a, 0.0), {"glow": 1.1, "ink": 0.1})
	# 主碑体（分段收分，略不规则，风格各异）
	var mon := _grp(root, Vector3(0.0, 0.40, 0.0), 0.0)
	match theme_idx:
		0:
			_box(mon, Vector3(0.0, 0.34, 0.0), Vector3(1.12, 0.64, 0.72), stone * 0.72)
			_box(mon, Vector3(0.0, 1.22, 0.0), Vector3(0.92, 1.10, 0.60), stone * 0.80)
			_box(mon, Vector3(0.0, 2.02, 0.0), Vector3(0.98, 0.42, 0.66), hi * 0.56)
			_cylinder_cap(mon, Vector3(0.0, 2.34, 0.0), 0.46, 0.50, 0.22, hi * 0.62)
			_box(mon, Vector3(0.0, 2.58, 0.0), Vector3(0.34, 0.26, 0.34), gold, Vector3(0.0, 0.0, PI * 0.25), {"ink": 0.35})
		1:
			_cyl(mon, Vector3(0.0, 1.25, 0.0), 0.36, 0.58, 2.25, stone * 0.80, Vector3.ZERO, 8)
			_cyl(mon, Vector3(0.0, 0.52, 0.0), 0.64, 0.70, 0.26, hi * 0.62, Vector3.ZERO, 8)
			_torus(mon, Vector3(0.0, 1.90, 0.0), 0.50, 0.64, _p("wood"), Vector3.ZERO, Vector3.ONE, {"rings": 16})
			for i in 4:
				var a2: float = float(i) * TAU / 4.0 + 0.4
				_ball(mon, Vector3(cos(a2) * 0.44, 2.42 + 0.06 * float(i % 2), sin(a2) * 0.44), Vector3(0.26, 0.20, 0.26), _p("leaf_hi"), Vector3.ZERO, {"segs": 9})
			_ball(mon, Vector3(0.0, 2.62, 0.0), Vector3(0.28, 0.24, 0.28), _p("leaf_hi"), Vector3.ZERO, {"segs": 9})
		2:
			_box(mon, Vector3(0.0, 0.32, 0.0), Vector3(1.18, 0.60, 0.78), stone * 0.78)
			_box(mon, Vector3(0.0, 1.14, 0.0), Vector3(0.92, 1.06, 0.62), stone * 0.84)
			_box(mon, Vector3(0.0, 1.86, 0.0), Vector3(1.06, 0.34, 0.72), stone * 0.76)
			for sx in [-1.0, 1.0]:
				_box(mon, Vector3(sx * 0.50, 1.30, 0.0), Vector3(0.14, 1.95, 0.70), _p("iron") * 1.15, Vector3.ZERO, {"ink": 0.5})
				_box(mon, Vector3(sx * 0.52, 1.70, 0.0), Vector3(0.10, 0.10, 0.74), gold, Vector3.ZERO, {"ink": 0.3})
				_cyl(mon, Vector3(sx * 0.42, 2.22, 0.0), 0.20, 0.28, 0.46, stone * 0.70, Vector3.ZERO, 6)
		3:
			_box(mon, Vector3(0.0, 1.20, 0.0), Vector3(0.78, 2.20, 0.58), stone * 0.76, Vector3(0.06, 0.0, 0.05))
			_box(mon, Vector3(0.10, 2.18, 0.0), Vector3(0.74, 0.42, 0.56), hi * 0.60, Vector3(0.06, 0.0, 0.16))
			_limb(mon, Vector3(0.20, 2.30, 0.0), Vector3(0.46, 2.86, 0.02), 0.12, 0.02, _p("roof_b"), 6)
			_limb(mon, Vector3(-0.16, 2.30, 0.0), Vector3(-0.40, 2.74, 0.02), 0.10, 0.02, _p("roof_b"), 6)
		_:
			_box(mon, Vector3(0.0, 0.30, 0.0), Vector3(1.20, 0.60, 0.82), dk * 1.16)
			_cyl(mon, Vector3(0.0, 1.40, 0.0), 0.28, 0.56, 1.80, stone * 0.72, Vector3.ZERO, 5)
			_cyl(mon, Vector3(0.0, 2.36, 0.0), 0.05, 0.30, 0.72, dk * 1.12, Vector3.ZERO, 5)
			for i in 4:
				var a3: float = float(i) * TAU / 4.0
				_cone(mon, Vector3(cos(a3) * 0.56, 1.58, sin(a3) * 0.56), 0.16, 0.86, dk * 1.10, Vector3(0.0, -a3, 0.18), 4)
	# 碑面符文（正面 + 侧面）
	var front_z: float = 0.40
	var rune_y: float = 1.72
	if theme_idx == 2:
		front_z = 0.40
	rune_y = 1.95 if theme_idx == 1 else (2.05 if theme_idx == 4 else 1.62)
	_box(mon, Vector3(0.0, rune_y, front_z), Vector3(0.24, 0.24, 0.06), rune_col, Vector3(0.0, 0.0, PI * 0.25), {"glow": 1.15, "ink": 0.1})
	_box(mon, Vector3(0.0, rune_y - 0.30, front_z), Vector3(0.08, 0.26, 0.05), rune_col, Vector3.ZERO, {"glow": 1.1, "ink": 0.1})
	_box(mon, Vector3(-0.15, rune_y - 0.40, front_z), Vector3(0.22, 0.06, 0.05), rune_col, Vector3.ZERO, {"glow": 1.1, "ink": 0.1})
	_box(mon, Vector3(0.15, rune_y - 0.40, front_z), Vector3(0.22, 0.06, 0.05), rune_col, Vector3.ZERO, {"glow": 1.1, "ink": 0.1})
	_box(mon, Vector3(0.0, rune_y - 0.62, front_z), Vector3(0.16, 0.16, 0.05), rune_col, Vector3(0.0, 0.0, PI * 0.25), {"glow": 1.15, "ink": 0.1})
	for sx in [-1.0, 1.0]:
		_box(mon, Vector3(sx * 0.45, 1.45, 0.0), Vector3(0.05, 0.32, 0.14), rune_col, Vector3.ZERO, {"glow": 1.0, "ink": 0.1})
		_box(mon, Vector3(sx * 0.45, 0.98, 0.0), Vector3(0.05, 0.10, 0.28), rune_col, Vector3.ZERO, {"glow": 1.0, "ink": 0.1})
	# 悬浮符文晶体（绕碑旋转）
	var ring := _grp(root, Vector3(0.0, 2.42, 0.0), 0.0)
	for i in 4:
		var a4: float = float(i) * TAU / 4.0
		var c := _grp(ring, Vector3(cos(a4) * 0.92, 0.12 * sin(float(i) * 1.7), sin(a4) * 0.80), 0.0)
		_cyl(c, Vector3.ZERO, 0.02, 0.12, 0.42, rune_col, Vector3(0.0, 0.0, 0.25 * float(i % 2 * 2 - 1)), 5, {"glow": 0.9, "ink": 0.25})
		_ball_glow(c, Vector3(0.0, 0.0, 0.0), Vector3(0.075, 0.10, 0.075), rune_col, 1.0)
	_add_float(ring, 0.10, 1.0, 0.55)
	# 光柱粒子与灯
	for i in 5:
		var a5: float = float(i) * TAU / 5.0 + 0.2
		var sp := _ball_glow(root, Vector3(cos(a5) * 0.68, 1.25 + 0.36 * sin(float(i) * 2.2), sin(a5) * 0.68),
			Vector3(0.05, 0.05, 0.05), rune_col, 1.0)
		_add_float(sp, 0.15, 1.25 + 0.15 * float(i), 0.0)
	_torus(root, Vector3(0.0, 0.415, 0.0), 0.80, 0.93, rune_col, Vector3.ZERO, Vector3(1.0, 0.05, 1.0), {"glow": 1.0, "ink": 0.1, "rings": 28})
	_omni(root, Vector3(0.0, 1.75, 0.75), rune_col, 1.0, 5.4)
	return root


func _cylinder_cap(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, col: Color) -> void:
	_cyl(parent, pos, r_top, r_bot, h, col, Vector3.ZERO, 12)


func make_pedestal(weapon_id: String, got: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "PedestalVisual"
	var stone: Color = _p("stone")
	var dk: Color = _p("stone_dk")
	var hi: Color = _p("stone_hi")
	var glow: Color = _p("glow")
	var gold: Color = _p("gold")
	# 圆形阶梯祭台
	_cyl(root, Vector3(0.0, 0.09, 0.0), 1.16, 1.32, 0.18, dk * 1.06, Vector3.ZERO, 10)
	_cyl(root, Vector3(0.0, 0.26, 0.0), 0.94, 1.08, 0.16, stone * 0.82, Vector3.ZERO, 10)
	_cyl(root, Vector3(0.0, 0.48, 0.0), 0.74, 0.86, 0.28, stone * 0.88, Vector3.ZERO, 10)
	_cyl(root, Vector3(0.0, 0.72, 0.0), 0.80, 0.80, 0.14, hi * 0.58, Vector3.ZERO, 10)
	_cyl(root, Vector3(0.0, 0.80, 0.0), 0.62, 0.70, 0.10, stone * 0.74, Vector3.ZERO, 10)
	# 四角立柱（带符文）
	for i in 4:
		var a: float = float(i) * TAU / 4.0 + PI * 0.25
		var px: float = cos(a) * 1.12
		var pz: float = sin(a) * 1.12
		var g := _grp(root, Vector3(px, 0.0, pz), -a)
		_box(g, Vector3(0.0, 0.62, 0.0), Vector3(0.26, 1.24, 0.26), stone * 0.80)
		_box(g, Vector3(0.0, 1.30, 0.0), Vector3(0.34, 0.14, 0.34), hi * 0.66)
		_box(g, Vector3(0.0, 1.46, 0.0), Vector3(0.18, 0.20, 0.18), glow, Vector3(0.0, 0.0, PI * 0.25), {"glow": 1.8, "ink": 0.1})
		_box(g, Vector3(0.0, 0.82, 0.14), Vector3(0.08, 0.34, 0.04), glow, Vector3.ZERO, {"glow": 1.6, "ink": 0.1})
	# 台面符环
	_torus(root, Vector3(0.0, 0.87, 0.0), 0.44, 0.54, glow, Vector3.ZERO, Vector3(1.0, 0.05, 1.0), {"glow": 1.6, "ink": 0.1, "rings": 22})
	_torus(root, Vector3(0.0, 0.865, 0.0), 0.62, 0.68, gold * 0.85, Vector3.ZERO, Vector3(1.0, 0.04, 1.0), {"rings": 22, "ink": 0.4})
	# 台心符文板
	_box(root, Vector3(0.0, 0.86, 0.0), Vector3(0.70, 0.05, 0.70), dk * 0.92, Vector3(0.0, PI * 0.25, 0.0), {"ink": 0.5})
	if weapon_id != "" and not got:
		# 悬浮武器
		var wcol: Color = glow
		match weapon_id:
			"bow": wcol = Color(0.52, 0.95, 0.62)
			"hammer": wcol = Color(1.0, 0.62, 0.28)
			"staff": wcol = Color(0.72, 0.44, 1.0)
			"dual": wcol = Color(0.82, 0.86, 0.96)
		var w := _make_weapon(weapon_id)
		w.position = Vector3(0.0, 1.86, 0.0)
		root.add_child(w)
		_add_float(w, 0.10, 1.4, 0.75)
		# 光柱与粒子
		var beam := _cyl(root, Vector3(0.0, 1.52, 0.0), 0.035, 0.16, 1.20, wcol, Vector3.ZERO, 8, {"glow": 1.1, "ink": 0.05, "shade": 1.0})
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in 3:
			var a2: float = float(i) * TAU / 3.0
			var sp := _ball_glow(root, Vector3(cos(a2) * 0.52, 1.52 + 0.24 * float(i), sin(a2) * 0.52), Vector3(0.06, 0.06, 0.06), wcol, 2.2)
			_add_float(sp, 0.14, 1.3 + 0.2 * float(i), 0.0)
		_omni(root, Vector3(0.0, 1.85, 0.35), wcol, 1.3, 5.5)
	else:
		# 已取走：祭台中央留下一圈暗淡符光
		_torus(root, Vector3(0.0, 0.88, 0.0), 0.20, 0.29, gold * 0.72, Vector3.ZERO, Vector3(1.0, 0.05, 1.0), {"rings": 18})
		_omni(root, Vector3(0.0, 1.0, 0.25), glow, 0.5, 4.0)
	return root


func _make_weapon(id: String) -> Node3D:
	var g := Node3D.new()
	var wood_col: Color = Color(0.42, 0.27, 0.15)
	var gold: Color = Color(0.85, 0.65, 0.27)
	match id:
		"bow":
			# 精灵长弓：弯月弓身 + 弦 + 叶饰
			var leaf_col: Color = Color(0.30, 0.68, 0.28)
			var prev := Vector3(0.0, 0.78, 0.0)
			var pts: Array = [Vector3(0.0, 0.78, 0.0), Vector3(0.24, 0.52, 0.0), Vector3(0.34, 0.22, 0.0),
				Vector3(0.34, -0.16, 0.0), Vector3(0.24, -0.46, 0.0), Vector3(0.0, -0.74, 0.0)]
			for i in range(1, pts.size()):
				var p: Vector3 = pts[i]
				_limb(g, prev, p, 0.065 - 0.008 * float(i), 0.060 - 0.008 * float(i), wood_col if i < 4 else leaf_col * 0.9, 7)
				prev = p
			# 弦
			_limb(g, Vector3(0.0, 0.78, 0.0), Vector3(0.0, -0.74, 0.0), 0.014, 0.014, Color(0.86, 0.84, 0.72), 5, {"ink": 0.35})
			# 握把与宝石
			_cyl(g, Vector3(0.34, 0.03, 0.0), 0.075, 0.075, 0.30, _p("wood_dk"), Vector3.ZERO, 8)
			_ball_glow(g, Vector3(0.36, 0.03, 0.06), Vector3(0.07, 0.07, 0.06), Color(0.45, 0.86, 0.55), 1.3)
			# 叶饰
			_ball(g, Vector3(0.06, 0.82, 0.0), Vector3(0.14, 0.08, 0.06), leaf_col, Vector3(0.0, 0.0, 0.5))
			_ball(g, Vector3(0.06, -0.78, 0.0), Vector3(0.14, 0.08, 0.06), leaf_col, Vector3(0.0, 0.0, -0.5))
			_ball(g, Vector3(0.33, 0.28, 0.02), Vector3(0.07, 0.045, 0.04), gold, Vector3(0.0, 0.0, 0.4))
		"hammer":
			# 矮人重锤：长柄 + 符文锤头
			_limb(g, Vector3(0.0, -0.62, 0.0), Vector3(0.0, 0.46, 0.0), 0.065, 0.075, wood_col, 8)
			for y in [-0.58, -0.30, 0.10, 0.36]:
				_cyl(g, Vector3(0.0, y, 0.0), 0.082, 0.082, 0.08, _p("iron"), Vector3.ZERO, 8)
			_ball(g, Vector3(0.0, -0.68, 0.0), Vector3(0.10, 0.10, 0.10), _p("iron_hi") * 0.9)
			# 锤头
			_box(g, Vector3(0.0, 0.56, 0.0), Vector3(0.92, 0.42, 0.48), _p("iron") * 1.2)
			_box(g, Vector3(-0.48, 0.56, 0.0), Vector3(0.12, 0.46, 0.44), _p("iron_hi") * 1.05)
			_box(g, Vector3(0.48, 0.56, 0.0), Vector3(0.12, 0.46, 0.44), _p("iron_hi") * 1.05)
			_box(g, Vector3(0.0, 0.56, 0.24), Vector3(0.34, 0.24, 0.06), _p("glow"), Vector3.ZERO, {"glow": 1.8, "ink": 0.1})
			_box(g, Vector3(0.0, 0.56, -0.24), Vector3(0.34, 0.24, 0.06), _p("glow"), Vector3.ZERO, {"glow": 1.8, "ink": 0.1})
			_box(g, Vector3(0.0, 0.80, 0.0), Vector3(0.28, 0.10, 0.20), gold, Vector3.ZERO, {"ink": 0.35})
			_ball_glow(g, Vector3(0.0, 0.56, 0.30), Vector3(0.075, 0.075, 0.05), _p("glow"), 1.8)
			_ball_glow(g, Vector3(0.0, 0.56, -0.30), Vector3(0.075, 0.075, 0.05), _p("glow"), 1.8)
		_:
			# 女巫法杖：扭曲木杖 + 月牙 + 紫色宝珠 + 飘带
			var dark_wood: Color = Color(0.24, 0.17, 0.28)
			var prev2 := Vector3(0.0, -0.72, 0.0)
			var spts: Array = [Vector3(0.0, -0.72, 0.0), Vector3(0.06, -0.35, 0.0), Vector3(-0.04, 0.02, 0.0),
				Vector3(0.08, 0.34, 0.0), Vector3(0.0, 0.58, 0.0)]
			for i in range(1, spts.size()):
				_limb(g, prev2, spts[i], 0.06, 0.052, dark_wood, 7)
				prev2 = spts[i]
			# 杖头月牙（用两段弯角组成）
			_limb(g, Vector3(0.0, 0.58, 0.0), Vector3(-0.24, 0.78, 0.0), 0.065, 0.05, dark_wood, 6)
			_limb(g, Vector3(-0.24, 0.78, 0.0), Vector3(-0.28, 1.04, 0.0), 0.05, 0.025, dark_wood, 6)
			_limb(g, Vector3(0.0, 0.58, 0.0), Vector3(0.28, 0.82, 0.0), 0.055, 0.04, dark_wood, 6)
			_limb(g, Vector3(0.28, 0.82, 0.0), Vector3(0.24, 1.08, 0.0), 0.04, 0.02, dark_wood, 6)
			var orb_col: Color = Color(0.72, 0.42, 1.0)
			_ball_glow(g, Vector3(0.0, 0.85, 0.0), Vector3(0.15, 0.15, 0.15), orb_col, 1.5)
			_torus(g, Vector3(0.0, 0.85, 0.0), 0.22, 0.29, gold * 0.9, Vector3(PI * 0.5, 0.0, 0.0), Vector3.ONE, {"rings": 18, "ink": 0.35})
			# 飘带
			_limb(g, Vector3(0.0, 0.46, 0.02), Vector3(0.28, 0.24, 0.10), 0.035, 0.025, Color(0.48, 0.22, 0.66), 5)
			_limb(g, Vector3(0.28, 0.24, 0.10), Vector3(0.20, -0.04, 0.05), 0.025, 0.015, Color(0.48, 0.22, 0.66), 5)
			_limb(g, Vector3(0.0, 0.46, -0.02), Vector3(-0.26, 0.18, -0.08), 0.032, 0.02, Color(0.36, 0.16, 0.52), 5)
			_ball(g, Vector3(-0.04, 0.02, 0.04), Vector3(0.08, 0.10, 0.08), orb_col, Vector3.ZERO, {"glow": 0.8, "segs": 8})
	return g


func make_npc(npc_id: String, target_h: float = 2.0) -> Node3D:
	var node: Node3D = HubNpcArt.build(self, npc_id)
	var dh: float = HubNpcArt.design_h(npc_id)
	if dh > 0.01:
		node.scale = Vector3.ONE * (target_h / dh)
	return node