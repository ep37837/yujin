extends Node3D
## 2D 手绘场景里的 3D 建筑/布景：给平面手绘底图加上真正的立体建筑，制造纵深与 3D 感。
##
## 设计原则：
## - 2D 底图继续铺满全屏（保留手绘场景观感），本脚本在底图的地面上叠一层纯 3D 建筑：
##   石柱廊、火盆（带火光地面光晕/跳动火苗）、战斗房残墙、宝箱房石台+宝箱、商店房木摊位、BOSS 房环形巨门。
## - 所有建筑尺寸按主角高度 2.35m 校准（宝箱约 1.2m、摊位高约 3m、BOSS 门高约 4.8m），不会再出现比例失调。
## - 材质用 toon_prop.gdshader（3 档硬边明暗 + 墨线描边），无光照着色，贴合《哈迪斯》式平涂手绘风格。
## - 主要建筑带碰撞体（layer 1），角色不会穿模穿过去。

const SHADOW_TEX := preload("res://assets/sprites/shadow.png")
const TOON_SHADER := preload("res://assets/shaders/toon_prop.gdshader")
const OUTLINE_SHADER := preload("res://assets/shaders/toon_outline.gdshader")

const HERO_H := 2.35                 # 主角高度（米），所有建筑按这个比例校准

## 5 个大层的建筑配色（都偏灰、低饱和，能融进手绘底图）
const PALETTES := {
	"kingdom": {
		"stone": Color("#4f6b82"), "stone_light": Color("#7e9bb0"), "stone_dark": Color("#24384b"),
		"wood": Color("#4f3622"), "wood_light": Color("#74512f"), "cloth": Color("#24508a"),
		"cloth_light": Color("#cfc2a2"), "accent": Color("#c99538"), "flame": Color("#ff8a2a"),
		"flame_core": Color("#ffe08a"), "glow": Color("#ff8324"),
	},
	"elf": {
		"stone": Color("#46653e"), "stone_light": Color("#78965f"), "stone_dark": Color("#243b27"),
		"wood": Color("#4a3320"), "wood_light": Color("#6f5232"), "cloth": Color("#2f6a3f"),
		"cloth_light": Color("#cfd2a6"), "accent": Color("#b6c85a"), "flame": Color("#9cff5a"),
		"flame_core": Color("#eaffc0"), "glow": Color("#a4ff66"),
	},
	"dwarf": {
		"stone": Color("#644f43"), "stone_light": Color("#907866"), "stone_dark": Color("#2f231e"),
		"wood": Color("#4c3220"), "wood_light": Color("#74512f"), "cloth": Color("#8f3a20"),
		"cloth_light": Color("#d4b982"), "accent": Color("#e09a32"), "flame": Color("#ffa235"),
		"flame_core": Color("#ffe6a8"), "glow": Color("#ff9c30"),
	},
	"witch": {
		"stone": Color("#4b557c"), "stone_light": Color("#7b86ad"), "stone_dark": Color("#262d4f"),
		"wood": Color("#3f3149"), "wood_light": Color("#665277"), "cloth": Color("#5b328a"),
		"cloth_light": Color("#c2b2dd"), "accent": Color("#69cfb8"), "flame": Color("#a35aff"),
		"flame_core": Color("#e8ccff"), "glow": Color("#a35aff"),
	},
	"demon": {
		"stone": Color("#5c383a"), "stone_light": Color("#8a5c5a"), "stone_dark": Color("#2a191b"),
		"wood": Color("#3f221e"), "wood_light": Color("#693e32"), "cloth": Color("#821919"),
		"cloth_light": Color("#cfa062"), "accent": Color("#f0a132"), "flame": Color("#ff4f22"),
		"flame_core": Color("#ffd28f"), "glow": Color("#ff4f22"),
	},
}

## 主建筑名（自检用）：战斗/起点房=柱廊 pillars；宝箱房=chest；商店房=stall；BOSS 房=gate
var feature: String = ""
var theme_id: String = ""
var room_type: String = ""
var has_north_door: bool = false

var _mat_cache: Dictionary = {}
var _outline_mat: ShaderMaterial = null
var _shadow_mat: StandardMaterial3D = null
var _pool_tex: GradientTexture2D = null
var _counts: Dictionary = {}
var _flames: Array = []     # {"node": MeshInstance3D, "base": Vector3, "phase": float}
var _pools: Array = []      # {"mat": StandardMaterial3D, "base": float, "phase": float}
var _t: float = 0.0


func _ready() -> void:
	_ensure_inited()


func _ensure_inited() -> void:
	if _outline_mat != null:
		return
	_outline_mat = ShaderMaterial.new()
	_outline_mat.shader = OUTLINE_SHADER
	_outline_mat.set_shader_parameter("outline_color", Color(0.03, 0.035, 0.06))
	_outline_mat.set_shader_parameter("outline_width", 0.085)

	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_texture = SHADOW_TEX
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([
		Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0),
	])
	_pool_tex = GradientTexture2D.new()
	_pool_tex.gradient = g
	_pool_tex.fill = GradientTexture2D.FILL_RADIAL
	_pool_tex.fill_from = Vector2(0.5, 0.5)
	_pool_tex.fill_to = Vector2(1.0, 0.5)
	_pool_tex.width = 128
	_pool_tex.height = 128


## 清空当前房间的所有 3D 建筑
func clear_props() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_flames.clear()
	_pools.clear()
	_counts.clear()
	feature = ""
	_mats_reset()


func _mats_reset() -> void:
	# 保留 _mat_cache 的颜色缓存（跨房间复用材质），不需要清空
	pass


## 按 大层主题 × 房型 生成当前房间的 3D 建筑
func apply(theme_id_in: String, room_type_in: String, north_door: bool) -> void:
	_ensure_inited()
	clear_props()
	theme_id = theme_id_in if PALETTES.has(theme_id_in) else "kingdom"
	room_type = room_type_in
	has_north_door = north_door
	var pal: Dictionary = PALETTES[theme_id]
	match room_type_in:
		"treasure":
			feature = "chest"
			_build_treasure(pal)
		"shop":
			feature = "stall"
			_build_shop(pal)
		"boss":
			feature = "gate"
			_build_boss(pal)
		_:
			feature = "pillars"
			_build_battle(pal)
	visible = true


func prop_count(kind: String) -> int:
	return int(_counts.get(kind, 0))


func _reg(kind: String) -> int:
	var n: int = int(_counts.get(kind, 0)) + 1
	_counts[kind] = n
	return n


## 本房型主建筑节点（自检用）：chest / stall / gate，找不到返回 null
func main_building() -> Node3D:
	match feature:
		"chest":
			return find_child("Chest", true, false) as Node3D
		"stall":
			return find_child("Stall", true, false) as Node3D
		"gate":
			return find_child("BossGate", true, false) as Node3D
	return null


# ================================================================ 材质 / 基础构件

func _toon_mat(color: Color, outline: bool = true, glow: float = 0.0, glow_col: Color = Color.WHITE) -> ShaderMaterial:
	var key: String = "%s|%s|%.2f|%s" % [color.to_html(false), str(outline), glow, glow_col.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = TOON_SHADER
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("shade_color", color.darkened(0.6).lerp(Color(0.06, 0.07, 0.14), 0.22))
	m.set_shader_parameter("highlight_color", color.lightened(0.45).lerp(Color(1.0, 0.95, 0.82), 0.35))
	m.set_shader_parameter("light_dir", Vector3(-0.5, 0.75, 0.35))
	m.set_shader_parameter("glow_strength", glow)
	m.set_shader_parameter("glow_color", glow_col)
	if outline:
		m.next_pass = _outline_mat
	_mat_cache[key] = m
	return m


func _mk_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, nm: String = "", outline: bool = true, glow: float = 0.0, glow_col: Color = Color.WHITE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _toon_mat(color, outline, glow, glow_col)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if nm != "":
		mi.name = nm
	parent.add_child(mi)
	return mi


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, nm: String = "", outline: bool = true, glow: float = 0.0, glow_col: Color = Color.WHITE) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return _mk_mesh(parent, m, pos, color, rot_deg, nm, outline, glow, glow_col)


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, segs: int = 10, nm: String = "", outline: bool = true, glow: float = 0.0, glow_col: Color = Color.WHITE) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return _mk_mesh(parent, m, pos, color, rot_deg, nm, outline, glow, glow_col)


func _add_sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, scale_v: Vector3 = Vector3.ONE, nm: String = "", outline: bool = true, glow: float = 0.0, glow_col: Color = Color.WHITE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	var mi := _mk_mesh(parent, m, pos, color, Vector3.ZERO, nm, outline, glow, glow_col)
	mi.scale = scale_v
	return mi


func _add_torus(parent: Node3D, inner: float, outer: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, nm: String = "", outline: bool = true, glow: float = 0.0, glow_col: Color = Color.WHITE, rings: int = 18, ring_segs: int = 8) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = rings
	m.ring_segments = ring_segs
	return _mk_mesh(parent, m, pos, color, rot_deg, nm, outline, glow, glow_col)


func _add_shadow(parent: Node3D, pos: Vector3, size: Vector2) -> void:
	var q := QuadMesh.new()
	q.size = size
	q.material = _shadow_mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(pos.x, 0.028, pos.z)
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## 地面火光/暖光光晕（加色混合贴在地面上，模拟 2D 背景上的打光）
func _add_pool(parent: Node3D, pos: Vector3, size: Vector2, color: Color, alpha: float) -> void:
	var q := QuadMesh.new()
	q.size = size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _pool_tex
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = Vector3(pos.x, 0.038, pos.z)
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_pools.append({"mat": mat, "base": alpha, "phase": randf() * TAU})


func _add_cylinder_collider(parent: Node3D, pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	cs.position = Vector3(0, height * 0.5, 0)
	body.add_child(cs)
	parent.add_child(body)


func _add_box_collider(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)


# ================================================================ 通用建筑构件

## 石柱：底座 + 柱身 + 柱头；broken=true 时是断柱（顶部斜断 + 碎石）
func _add_pillar(parent: Node3D, pos: Vector3, h: float, pal: Dictionary, broken: bool = false) -> Node3D:
	var idx: int = _reg("pillar")
	var n := Node3D.new()
	n.name = "Pillar%d" % idx
	n.position = pos
	parent.add_child(n)
	_add_shadow(n, Vector3.ZERO, Vector2(1.75, 1.45))
	_add_box(n, Vector3(1.24, 0.30, 1.24), Vector3(0, 0.15, 0), pal["stone_dark"], Vector3.ZERO, "Plinth")
	_add_box(n, Vector3(0.96, 0.22, 0.96), Vector3(0, 0.41, 0), pal["stone"], Vector3.ZERO, "Base")
	var shaft_bottom := 0.52
	var sh_h: float = maxf(h - 0.95, 1.0) if broken else (h - 1.08)
	# 中段石箍：让柱身不只是一个光圆柱，更有雕刻建筑感
	var band_y: float = shaft_bottom + sh_h * 0.42
	_add_torus(n, 0.35, 0.45, Vector3(0, band_y, 0), pal["stone_dark"], Vector3.ZERO, "ShaftBand", true, 0.0, Color.WHITE, 12, 6)
	if broken:
		_add_cyl(n, 0.35, 0.42, sh_h, Vector3(0, shaft_bottom + sh_h * 0.5, 0), pal["stone"], Vector3.ZERO, 10, "Shaft")
		_add_box(n, Vector3(0.78, 0.34, 0.78), Vector3(0.02, shaft_bottom + sh_h + 0.10, 0.02), pal["stone_dark"], Vector3(14, 22, 9), "BrokenTop")
		_add_box(n, Vector3(0.44, 0.26, 0.38), Vector3(0.62, 0.13, 0.48), pal["stone_dark"], Vector3(0, 25, 8), "Rubble")
	else:
		_add_cyl(n, 0.34, 0.42, sh_h, Vector3(0, shaft_bottom + sh_h * 0.5, 0), pal["stone"], Vector3.ZERO, 10, "Shaft")
		var cap_y: float = shaft_bottom + sh_h
		_add_box(n, Vector3(1.04, 0.26, 1.04), Vector3(0, cap_y + 0.13, 0), pal["stone_light"], Vector3.ZERO, "Capital")
		_add_box(n, Vector3(1.24, 0.16, 1.24), Vector3(0, cap_y + 0.34, 0), pal["stone_light"], Vector3.ZERO, "Abacus")
	_add_cylinder_collider(n, Vector3.ZERO, 0.46, 2.2)
	return n


## 火盆：底座 + 立柱 + 火盆 + 跳动火苗 + 地面暖光
func _add_brazier(parent: Node3D, pos: Vector3, pal: Dictionary, scale_v: float = 1.0, big: bool = false) -> Node3D:
	var idx: int = _reg("brazier")
	var n := Node3D.new()
	n.name = "Brazier%d" % idx
	n.position = pos
	parent.add_child(n)
	var s: float = scale_v
	_add_shadow(n, Vector3.ZERO, Vector2(1.8 * s, 1.5 * s))
	_add_box(n, Vector3(0.72 * s, 0.16 * s, 0.72 * s), Vector3(0, 0.08 * s, 0), pal["stone_dark"], Vector3.ZERO, "Base")
	_add_cyl(n, 0.14 * s, 0.22 * s, 0.92 * s, Vector3(0, 0.62 * s, 0), pal["stone"], Vector3.ZERO, 8, "Stem")
	_add_cyl(n, 0.48 * s, 0.20 * s, 0.30 * s, Vector3(0, 1.23 * s, 0), pal["stone_dark"], Vector3.ZERO, 10, "Bowl")
	_add_torus(n, 0.38 * s, 0.50 * s, Vector3(0, 1.39 * s, 0), pal["accent"], Vector3.ZERO, "Rim", true, 0.0, Color.WHITE, 14, 6)
	# 火苗：外焰 + 内焰 + 亮核（无描边、发光）
	var fo := _add_cyl(n, 0.02 * s, 0.34 * s, 1.05 * s, Vector3(0, 1.86 * s, 0), pal["flame"], Vector3.ZERO, 6, "FlameOuter", false, 0.30, pal["flame"])
	var fo2 := _add_cyl(n, 0.01 * s, 0.20 * s, 0.68 * s, Vector3(0.16 * s, 1.78 * s, 0.04 * s), pal["flame"], Vector3(0, 0, -14), 6, "FlameSide", false, 0.30, pal["flame"])
	var fi := _add_cyl(n, 0.01 * s, 0.17 * s, 0.58 * s, Vector3(0, 1.68 * s, 0), pal["flame_core"], Vector3.ZERO, 6, "FlameInner", false, 0.42, pal["flame_core"])
	_add_sphere(n, 0.16 * s, Vector3(0, 1.42 * s, 0), pal["flame_core"], Vector3.ONE, "FlameCore", false, 0.5, pal["flame_core"])
	var ph: float = randf() * TAU
	_flames.append({"node": fo, "base": fo.scale, "phase": ph})
	_flames.append({"node": fo2, "base": fo2.scale, "phase": ph + 0.7})
	_flames.append({"node": fi, "base": fi.scale, "phase": ph + 1.3})
	_add_pool(n, Vector3(0, 0, 0.15), Vector2(4.4 * s, 2.8 * s), pal["glow"], 0.30 if not big else 0.36)
	_add_cylinder_collider(n, Vector3.ZERO, 0.44 * s, 1.6 * s)
	return n


## 6 根石柱的柱廊：近景左右两根大柱 + 中景两根 + 后景两根断柱（按主角比例校准，3.3~4.2m 高）
func _add_colonnade(pal: Dictionary) -> void:
	_add_pillar(self, Vector3(-13.35, 0, 1.6), 3.4, pal, false)
	_add_pillar(self, Vector3(13.35, 0, 1.6), 3.4, pal, false)
	_add_pillar(self, Vector3(-14.05, 0, -2.2), 4.1, pal, false)
	_add_pillar(self, Vector3(14.05, 0, -2.2), 4.1, pal, false)
	_add_pillar(self, Vector3(-7.4, 0, -6.5), 4.2, pal, true)
	_add_pillar(self, Vector3(7.4, 0, -6.5), 4.2, pal, true)


# ================================================================ 各房型建筑

## 战斗房 / 起点房：柱廊 + 两个火盆（后场保持干净，不挡住手绘底图的远景）
func _build_battle(pal: Dictionary) -> void:
	_add_colonnade(pal)
	_add_brazier(self, Vector3(-8.8, 0, -4.9), pal, 1.0)
	_add_brazier(self, Vector3(8.8, 0, -4.9), pal, 1.0)


## 宝箱房：柱廊 + 双层石台 + 3D 宝箱（约 1.2m 高）+ 两侧金火盆 + 金色光晕
func _build_treasure(pal: Dictionary) -> void:
	_add_colonnade(pal)
	var cx := 0.0
	var cz := -5.05
	# 石台（两级）
	_add_shadow(self, Vector3(cx, 0, cz), Vector2(4.4, 2.6))
	_add_box(self, Vector3(3.7, 0.22, 2.15), Vector3(cx, 0.11, cz), pal["stone_dark"], Vector3.ZERO, "DaisBase")
	_add_box(self, Vector3(3.0, 0.22, 1.65), Vector3(cx, 0.33, cz), pal["stone"], Vector3.ZERO, "DaisMid")
	_add_box(self, Vector3(2.4, 0.16, 1.28), Vector3(cx, 0.52, cz), pal["stone_light"], Vector3.ZERO, "DaisTop")
	_add_box_collider(self, Vector3(cx, 0.35, cz), Vector3(3.6, 0.7, 2.0))
	# 宝箱（站在石台顶面 y=0.60）
	_build_chest(pal, Vector3(cx, 0.60, cz))
	# 两侧金火盆
	_add_brazier(self, Vector3(cx - 2.65, 0, -4.85), pal, 0.95)
	_add_brazier(self, Vector3(cx + 2.65, 0, -4.85), pal, 0.95)
	_add_pool(self, Vector3(cx, 0, -4.5), Vector2(5.8, 3.5), pal["accent"], 0.36)


func _build_chest(pal: Dictionary, pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = "Chest"
	n.position = pos
	add_child(n)
	_add_shadow(n, Vector3(0, 0.01, 0), Vector2(2.0, 1.25))
	# 箱体
	_add_box(n, Vector3(1.6, 0.72, 0.95), Vector3(0, 0.36, 0), pal["wood"], Vector3.ZERO, "ChestBody")
	# 箱盖：横置圆柱做成拱形盖子，下半截藏在箱体里
	_add_cyl(n, 0.46, 0.46, 1.62, Vector3(0, 0.72, 0), pal["wood_light"], Vector3(0, 0, 90), 12, "ChestLid")
	# 金色包边 + 盖箍
	for gx in [-0.92, 0.92]:
		_add_box(n, Vector3(0.10, 0.74, 0.99), Vector3(gx, 0.37, 0), pal["accent"], Vector3.ZERO, "ChestBand")
	for gx in [-0.52, 0.52]:
		_add_torus(n, 0.44, 0.53, Vector3(gx, 0.72, 0), pal["accent"], Vector3(0, 0, 90), "LidBand", true, 0.0, Color.WHITE, 14, 6)
	# 锁扣 + 发光宝石
	_add_box(n, Vector3(0.28, 0.30, 0.08), Vector3(0, 0.60, 0.50), pal["accent"], Vector3.ZERO, "LockPlate")
	_add_sphere(n, 0.10, Vector3(0, 0.60, 0.56), pal["flame_core"], Vector3(1, 1, 0.6), "LockGem", true, 0.65, pal["flame"])
	# 四只包金脚
	for fx in [-0.70, 0.70]:
		for fz in [-0.36, 0.36]:
			_add_box(n, Vector3(0.16, 0.12, 0.16), Vector3(fx, 0.06, fz), pal["accent"], Vector3.ZERO, "ChestFoot")


## 商店房：柱廊 + 3D 木摊位（柜台/条纹雨棚/货架药水瓶/吊灯/木桶木箱）+ 两侧火盆
func _build_shop(pal: Dictionary) -> void:
	_add_colonnade(pal)
	var sx: float = 5.4 if has_north_door else 0.0   # 北门存在时摊位向右让开，别挡住门
	_add_stall(pal, Vector3(sx, 0, -4.3))
	_add_brazier(self, Vector3(sx - 3.45, 0, -4.05), pal, 0.9)
	_add_brazier(self, Vector3(sx + 3.45, 0, -4.05), pal, 0.9)
	_add_pool(self, Vector3(sx, 0, -2.9), Vector2(6.0, 3.2), pal["flame"], 0.26)


func _add_stall(pal: Dictionary, pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = "Stall"
	n.position = pos
	add_child(n)
	_add_shadow(n, Vector3(0, 0, 0.15), Vector2(6.6, 2.7))
	# 柜台 + 台面
	_add_box(n, Vector3(4.9, 1.05, 1.2), Vector3(0, 0.525, 0), pal["wood"], Vector3.ZERO, "Counter")
	_add_box(n, Vector3(5.2, 0.14, 1.42), Vector3(0, 1.12, 0.05), pal["wood_light"], Vector3.ZERO, "CounterTop")
	# 柜台正面旗帜布 + 金边 + 菱形徽记
	_add_box(n, Vector3(3.5, 0.74, 0.07), Vector3(0, 0.55, 0.64), pal["cloth"], Vector3.ZERO, "Banner")
	_add_box(n, Vector3(3.56, 0.08, 0.09), Vector3(0, 0.94, 0.65), pal["accent"], Vector3.ZERO, "BannerTrimTop")
	_add_box(n, Vector3(3.56, 0.08, 0.09), Vector3(0, 0.16, 0.65), pal["accent"], Vector3.ZERO, "BannerTrimBot")
	_add_box(n, Vector3(0.36, 0.36, 0.06), Vector3(0, 0.55, 0.69), pal["accent"], Vector3(0, 0, 45), "Emblem")
	# 四根木柱
	for px in [-2.35, 2.35]:
		for pz in [-0.52, 0.58]:
			_add_box(n, Vector3(0.16, 2.95, 0.16), Vector3(px, 1.475, pz), pal["wood"], Vector3.ZERO, "Post")
	# 条纹雨棚（5 条布条前后倾斜）+ 前檐垂边
	for i in 5:
		var cx: float = -2.28 + float(i) * 1.14
		var col: Color = pal["cloth"] if i % 2 == 0 else pal["cloth_light"]
		_add_box(n, Vector3(1.08, 0.13, 2.2), Vector3(cx, 2.98, 0.02), col, Vector3(12, 0, 0), "Canopy%d" % i)
		_add_box(n, Vector3(1.08, 0.24, 0.08), Vector3(cx, 2.64, 1.10), col, Vector3.ZERO, "Valance%d" % i)
	# 后货架 + 两层隔板
	_add_box(n, Vector3(4.65, 1.8, 0.26), Vector3(0, 1.75, -0.56), pal["wood"], Vector3.ZERO, "Shelf")
	_add_box(n, Vector3(4.45, 0.08, 0.34), Vector3(0, 1.42, -0.42), pal["wood_light"], Vector3.ZERO, "ShelfBoardLow")
	_add_box(n, Vector3(4.45, 0.08, 0.34), Vector3(0, 2.04, -0.42), pal["wood_light"], Vector3.ZERO, "ShelfBoardHigh")
	# 货架药水瓶
	var bottle_cols: Array = [pal["accent"], pal["flame"], pal["cloth_light"], pal["flame_core"], Color("#7cc36a")]
	for bi in 9:
		var bx: float = -1.9 + float(bi) * 0.475
		var by: float = 1.60 if bi % 2 == 0 else 2.22
		var bc: Color = bottle_cols[bi % bottle_cols.size()]
		_add_cyl(n, 0.075, 0.095, 0.30, Vector3(bx, by + 0.15, -0.44), bc, Vector3.ZERO, 8, "Bottle%d" % bi)
		_add_sphere(n, 0.06, Vector3(bx, by + 0.33, -0.44), pal["wood_light"], Vector3(1, 0.7, 1), "Cork%d" % bi, false)
	# 两盏吊灯
	for lx in [-2.0, 2.0]:
		_add_cyl(n, 0.025, 0.025, 0.5, Vector3(lx, 2.66, 0.85), pal["stone_dark"], Vector3.ZERO, 6, "LanternChain", false)
		_add_box(n, Vector3(0.28, 0.34, 0.28), Vector3(lx, 2.26, 0.85), pal["flame_core"], Vector3.ZERO, "Lantern", true, 0.55, pal["flame"])
		_add_cyl(n, 0.02, 0.24, 0.16, Vector3(lx, 2.50, 0.85), pal["stone_dark"], Vector3.ZERO, 4, "LanternRoof")
	# 木箱与木桶
	_add_box(n, Vector3(0.86, 0.86, 0.86), Vector3(3.35, 0.43, -0.3), pal["wood"], Vector3.ZERO, "Crate")
	_add_box(n, Vector3(0.94, 0.10, 0.94), Vector3(3.35, 0.91, -0.3), pal["wood_light"], Vector3.ZERO, "CrateLid")
	_add_box(n, Vector3(0.58, 0.58, 0.58), Vector3(3.25, 0.29, 0.62), pal["wood_light"], Vector3(0, 18, 0), "CrateSmall")
	_add_cyl(n, 0.36, 0.44, 0.95, Vector3(-3.15, 0.475, -0.25), pal["wood"], Vector3.ZERO, 12, "Barrel")
	_add_cyl(n, 0.46, 0.46, 0.08, Vector3(-3.15, 0.78, -0.25), pal["stone_dark"], Vector3.ZERO, 12, "BarrelBandTop", false)
	_add_cyl(n, 0.46, 0.46, 0.08, Vector3(-3.15, 0.18, -0.25), pal["stone_dark"], Vector3.ZERO, 12, "BarrelBandBot", false)
	# 碰撞体：柜台主体 + 木箱
	_add_box_collider(n, Vector3(0, 1.0, 0), Vector3(5.0, 2.0, 1.45))
	_add_box_collider(n, Vector3(3.35, 0.45, -0.3), Vector3(0.95, 0.9, 0.95))
	_add_box_collider(n, Vector3(-3.15, 0.5, -0.25), Vector3(0.85, 1.0, 0.85))


## BOSS 房：柱廊 + 环形巨门（4.8m 高，带符文环/拱石/发光宝石/双柱旗幡）+ 大号火盆 + 地面法阵光晕
func _build_boss(pal: Dictionary) -> void:
	_add_colonnade(pal)
	_add_gate(pal, Vector3(0, 0, -5.55))
	_add_brazier(self, Vector3(-6.4, 0, -4.35), pal, 1.25, true)
	_add_brazier(self, Vector3(6.4, 0, -4.35), pal, 1.25, true)
	_add_pool(self, Vector3(0, 0, -4.3), Vector2(9.5, 4.8), pal["glow"], 0.30)


func _add_gate(pal: Dictionary, pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = "BossGate"
	n.position = pos
	add_child(n)
	_add_shadow(n, Vector3(0, 0, 0.1), Vector2(7.8, 2.4))
	# 台基两级（顶面 y=0.42）
	_add_box(n, Vector3(4.3, 0.20, 1.25), Vector3(0, 0.10, 0), pal["stone_dark"], Vector3.ZERO, "GateStepLow")
	_add_box(n, Vector3(3.4, 0.22, 1.05), Vector3(0, 0.31, 0), pal["stone_light"], Vector3.ZERO, "GateStepHigh")
	_add_box_collider(n, Vector3(0, 0.3, 0), Vector3(4.2, 0.6, 1.3))
	# 环形巨门：中心 y=2.62（外半径 2.20，底面落在台基 y=0.42，顶 4.82m）
	var cy := 2.62
	_add_torus(n, 1.68, 2.20, Vector3(0, cy, 0), pal["stone_dark"], Vector3(90, 0, 0), "GateRing", true, 0.0, Color.WHITE, 24, 10)
	_add_torus(n, 1.56, 1.72, Vector3(0, cy, 0.10), pal["accent"], Vector3(90, 0, 0), "GateRuneRing", true, 0.35, pal["accent"], 24, 8)
	# 环上拱石（右/右上/顶/左上/左）
	for i in 5:
		var a_deg: float = float(i) * 45.0
		var a: float = deg_to_rad(a_deg)
		var rr: float = 1.94
		_add_box(n, Vector3(0.56, 0.56, 0.78), Vector3(cos(a) * rr, cy + sin(a) * rr, 0.02), pal["stone_light"], Vector3(0, 0, a_deg), "Keystone%d" % i)
	# 顶部大拱心石 + 发光宝石
	_add_box(n, Vector3(0.82, 0.74, 0.90), Vector3(0, cy + 1.94, 0.06), pal["accent"], Vector3.ZERO, "KeystoneTop")
	_add_sphere(n, 0.24, Vector3(0, cy + 1.94, 0.54), pal["flame_core"], Vector3(1, 1, 0.7), "GateGem", true, 0.55, pal["accent"])
	# 门两侧石柱 + 旗幡
	for sx in [-1.0, 1.0]:
		_add_pillar(n, Vector3(sx * 3.55, 0, 0.15), 4.7, pal, false)
		_add_box(n, Vector3(1.02, 0.10, 0.10), Vector3(sx * 3.55, 3.95, 0.68), pal["stone_dark"], Vector3.ZERO, "BannerRod")
		_add_box(n, Vector3(0.84, 1.85, 0.07), Vector3(sx * 3.55, 2.98, 0.68), pal["cloth"], Vector3.ZERO, "Banner")
		_add_box(n, Vector3(0.86, 0.20, 0.09), Vector3(sx * 3.55, 2.14, 0.69), pal["accent"], Vector3.ZERO, "BannerTrim")
		_add_box(n, Vector3(0.30, 0.30, 0.06), Vector3(sx * 3.55, 3.15, 0.73), pal["accent"], Vector3(0, 0, 45), "BannerEmblem")


# ================================================================ 动画：火苗跳动 + 光晕呼吸

func _process(delta: float) -> void:
	if _flames.is_empty() and _pools.is_empty():
		return
	_t += delta
	for f in _flames:
		var node = f["node"]
		if not is_instance_valid(node):
			continue
		var b: Vector3 = f["base"]
		var ph: float = f["phase"]
		var ky: float = 0.92 + 0.09 * sin(_t * 9.0 + ph)
		var kx: float = 1.03 - 0.05 * sin(_t * 7.0 + ph)
		node.scale = Vector3(b.x * kx, b.y * ky, b.z * kx)
	for p in _pools:
		var mat: StandardMaterial3D = p["mat"]
		if mat == null:
			continue
		var c: Color = mat.albedo_color
		c.a = float(p["base"]) * (0.86 + 0.14 * sin(_t * 3.2 + float(p["phase"])))
		mat.albedo_color = c