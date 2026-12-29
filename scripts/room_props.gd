extends Node3D
## 局内场景布景：2D 手绘底图 + 手绘立牌式 3D 布景（柱子 / 火盆 / 宝箱 / 摊位 / BOSS 巨门）
##
## 设计原则：
## - 每张场景立牌都是 2D 手绘道具（assets/props/{theme}_{kind}.png，透明底），
##   以竖直 QuadMesh 立在 3D 地面上的真实 (x, z) 坐标处：近大远小、被角色遮挡/遮挡角色、
##   镜头轻微跟随主角时产生视差，和 2D 底图一起营造《哈迪斯》式手绘纵深。
## - 不再用几何体拼假建筑（之前被批像积木）；全部建筑素材逐张手绘风格生成，
##   5 大层 × 5 种道具 = 25 张。
## - 所有立牌按主角高度 2.35m 校准：石柱 4.0~5.6m、火盆 2.25~2.9m、宝箱 2.0m、
##   摊位 3.6m、BOSS 巨门 4.9m。
## - 每个道具带贴地阴影、地面火光/法阵光晕、呼吸光晕；火盆还有飘动火星，房间里有主题浮尘。
## - 主要建筑带碰撞体（layer 1），角色不会穿模走过去。

const SHADOW_TEX := preload("res://assets/sprites/shadow.png")
const PROP_SHADER := preload("res://assets/shaders/handdrawn_prop.gdshader")
const PROP_DIR := "res://assets/props/"
const HERO_H := 2.35                 # 主角高度（米），所有建筑按这个比例校准

const THEMES := ["kingdom", "elf", "dwarf", "witch", "demon"]
const KINDS := ["pillar", "brazier", "chest", "stall", "gate"]

## 5 个大层的氛围配色（用于火光、地面光晕、浮尘粒子；建筑本身的颜色来自手绘立牌）
const PALETTES := {
	"kingdom": {
		"stone": Color("#4f6b82"), "stone_light": Color("#7e9bb0"), "stone_dark": Color("#24384b"),
		"wood": Color("#4f3622"), "wood_light": Color("#74512f"), "cloth": Color("#24508a"),
		"cloth_light": Color("#cfc2a2"), "accent": Color("#c99538"), "flame": Color("#ff8a2a"),
		"flame_core": Color("#ffe08a"), "glow": Color("#ff8324"), "mote": Color("#ffc16b"),
	},
	"elf": {
		"stone": Color("#46653e"), "stone_light": Color("#78965f"), "stone_dark": Color("#243b27"),
		"wood": Color("#4a3320"), "wood_light": Color("#6f5232"), "cloth": Color("#2f6a3f"),
		"cloth_light": Color("#cfd2a6"), "accent": Color("#b6c85a"), "flame": Color("#9cff5a"),
		"flame_core": Color("#eaffc0"), "glow": Color("#a4ff66"), "mote": Color("#d2ff8f"),
	},
	"dwarf": {
		"stone": Color("#644f43"), "stone_light": Color("#907866"), "stone_dark": Color("#2f231e"),
		"wood": Color("#4c3220"), "wood_light": Color("#74512f"), "cloth": Color("#8f3a20"),
		"cloth_light": Color("#d4b982"), "accent": Color("#e09a32"), "flame": Color("#ffa235"),
		"flame_core": Color("#ffe6a8"), "glow": Color("#ff9c30"), "mote": Color("#ffc46e"),
	},
	"witch": {
		"stone": Color("#4b557c"), "stone_light": Color("#7b86ad"), "stone_dark": Color("#262d4f"),
		"wood": Color("#3f3149"), "wood_light": Color("#665277"), "cloth": Color("#5b328a"),
		"cloth_light": Color("#c2b2dd"), "accent": Color("#69cfb8"), "flame": Color("#a35aff"),
		"flame_core": Color("#e8ccff"), "glow": Color("#a35aff"), "mote": Color("#c9a2ff"),
	},
	"demon": {
		"stone": Color("#5c383a"), "stone_light": Color("#8a5c5a"), "stone_dark": Color("#2a191b"),
		"wood": Color("#3f221e"), "wood_light": Color("#693e32"), "cloth": Color("#821919"),
		"cloth_light": Color("#cfa062"), "accent": Color("#f0a132"), "flame": Color("#ff4f22"),
		"flame_core": Color("#ffd28f"), "glow": Color("#ff4f22"), "mote": Color("#ff8058"),
	},
}

## 主建筑名（自检用）：战斗/起点房=柱廊 pillars；宝箱房=chest；商店房=stall；BOSS 房=gate
var feature: String = ""
var theme_id: String = ""
var room_type: String = ""
var has_north_door: bool = false

var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}
var _shadow_mat: StandardMaterial3D = null
var _pool_tex: GradientTexture2D = null
var _glow_mat_cache: Dictionary = {}
var _counts: Dictionary = {}
var _pools: Array = []        # {"mat": StandardMaterial3D, "base": float, "phase": float}
var _occupied: Array = []     # {"pos": Vector2(x,z), "radius": float} 供主流程避让岩石/刷怪
var _t: float = 0.0


func _ready() -> void:
	_ensure_inited()


func _ensure_inited() -> void:
	if _shadow_mat != null:
		return
	_shadow_mat = StandardMaterial3D.new()
	_shadow_mat.albedo_texture = SHADOW_TEX
	_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([
		Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.0),
	])
	_pool_tex = GradientTexture2D.new()
	_pool_tex.gradient = g
	_pool_tex.fill = GradientTexture2D.FILL_RADIAL
	_pool_tex.fill_from = Vector2(0.5, 0.5)
	_pool_tex.fill_to = Vector2(1.0, 0.5)
	_pool_tex.width = 128
	_pool_tex.height = 128


## 清空当前房间的所有布景
func clear_props() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_pools.clear()
	_occupied.clear()
	_counts.clear()
	feature = ""


## 按 大层主题 × 房型 生成当前房间的布景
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


## 当前布景占用的平面位置与半径，供刷怪/摆岩石时避让
func obstacle_points() -> Array:
	return _occupied


# ================================================================ 手绘立牌 / 材质 / 特效基础

func _prop_tex(theme: String, kind: String) -> Texture2D:
	var path: String = "%s%s_%s.png" % [PROP_DIR, theme, kind]
	if _tex_cache.has(path):
		return _tex_cache[path]
	if not ResourceLoader.exists(path):
		push_warning("缺少手绘道具素材：%s" % path)
		return null
	var tex = load(path)
	if tex is Texture2D:
		_tex_cache[path] = tex
		return tex
	return null


func _stand_mat(theme: String, kind: String, tint: Color) -> ShaderMaterial:
	var key: String = "%s|%s|%s" % [theme, kind, tint.to_html(false)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var tex: Texture2D = _prop_tex(theme, kind)
	var m := ShaderMaterial.new()
	m.shader = PROP_SHADER
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("levels", 10.0)
	m.set_shader_parameter("grain", 0.045)
	_mat_cache[key] = m
	return m


## 在地上立一张手绘道具立牌：返回 {"node": Node3D, "width": float, "height": float, "tex": Texture2D}
## 立牌是竖直 QuadMesh（面朝 +Z，与相机朝向一致），底部贴在 y=0
func _add_stand(theme: String, kind: String, pos: Vector3, height: float, tint: Color = Color.WHITE, nm: String = "") -> Dictionary:
	var n := Node3D.new()
	if nm != "":
		n.name = nm
	n.position = pos
	add_child(n)
	var tex: Texture2D = _prop_tex(theme, kind)
	var width: float = height * 0.6
	if tex != null:
		var aspect: float = float(tex.get_width()) / float(maxi(tex.get_height(), 1))
		width = height * aspect
		var q := QuadMesh.new()
		q.size = Vector2(width, height)
		q.material = _stand_mat(theme, kind, tint)
		var mi := MeshInstance3D.new()
		mi.name = "Art"
		mi.mesh = q
		mi.position = Vector3(0.0, height * 0.5, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	return {"node": n, "width": width, "height": height, "tex": tex}


func _add_shadow(parent: Node3D, local_pos: Vector3, size: Vector2) -> void:
	var q := QuadMesh.new()
	q.size = size
	q.material = _shadow_mat
	var mi := MeshInstance3D.new()
	mi.name = "Shadow"
	mi.mesh = q
	mi.position = Vector3(local_pos.x, 0.026, local_pos.z)
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## 地面火光 / 法阵光晕（加色混合贴在地面上）
func _add_pool(parent: Node3D, local_pos: Vector3, size: Vector2, color: Color, alpha: float) -> void:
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
	mi.name = "Pool"
	mi.mesh = q
	mi.position = Vector3(local_pos.x, 0.038, local_pos.z)
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_pools.append({"mat": mat, "base": alpha, "phase": randf() * TAU})


## 竖直光晕（加色混合，让火焰 / 宝箱 / 巨门有柔光）
func _add_glow(parent: Node3D, local_pos: Vector3, size: Vector2, color: Color, alpha: float) -> void:
	var key: String = "%s|%.2f" % [color.to_html(false), alpha]
	var mat: StandardMaterial3D
	if _glow_mat_cache.has(key):
		mat = _glow_mat_cache[key]
	else:
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = _pool_tex
		mat.albedo_color = Color(color.r, color.g, color.b, alpha)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_receive_shadows = true
		_glow_mat_cache[key] = mat
	var q := QuadMesh.new()
	q.size = size
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.name = "Glow"
	mi.mesh = q
	mi.position = local_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if not _pools.any(func(p): return p["mat"] == mat):
		_pools.append({"mat": mat, "base": alpha, "phase": randf() * TAU})


func _add_cylinder_collider(parent: Node3D, pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Collider"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	cs.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(cs)
	parent.add_child(body)


func _add_box_collider(parent: Node3D, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Collider"
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = center
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)


# ================================================================ 通用布景：石柱 / 火盆 / 柱廊

## 手绘石柱立牌：tint 用来压暗前景石柱（做前景剪影，拉纵深）
func _add_pillar(pal: Dictionary, pos: Vector3, height: float, tint: Color = Color.WHITE) -> Node3D:
	var idx: int = _reg("pillar")
	var st: Dictionary = _add_stand(theme_id, "pillar", pos, height, tint, "Pillar%d" % idx)
	var n: Node3D = st["node"]
	var w: float = st["width"]
	_add_shadow(n, Vector3(0, 0, 0.35), Vector2(w * 1.3, w * 0.78))
	var rad: float = maxf(0.42, w * 0.26)
	_add_cylinder_collider(n, Vector3.ZERO, rad, 2.2)
	_occupied.append({"pos": Vector2(pos.x, pos.z), "radius": rad + 0.35})
	return n


## 手绘火盆立牌 + 地面火光 + 火光光晕 + 火星粒子 + 碰撞体
func _add_brazier(pal: Dictionary, pos: Vector3, height: float, big: bool = false) -> Node3D:
	var idx: int = _reg("brazier")
	var st: Dictionary = _add_stand(theme_id, "brazier", pos, height, Color.WHITE, "Brazier%d" % idx)
	var n: Node3D = st["node"]
	var w: float = st["width"]
	_add_shadow(n, Vector3(0, 0, 0.25), Vector2(w * 1.45, w * 0.82))
	_add_pool(n, Vector3(0, 0, 0.25), Vector2(w * 2.3, w * 1.35), pal["glow"], 0.22 if big else 0.17)
	_add_glow(n, Vector3(0, height * 0.74, 0.12), Vector2(w * 1.45, w * 1.45), pal["flame"], 0.10 if big else 0.08)
	var rad: float = maxf(0.36, w * 0.28)
	_add_cylinder_collider(n, Vector3.ZERO, rad, 1.5)
	_occupied.append({"pos": Vector2(pos.x, pos.z), "radius": rad + 0.35})
	return n


## 柱廊：远景柱（门两侧）+ 中景侧柱 + 近景压暗大柱，三层纵深把房间框起来
func _add_colonnade(pal: Dictionary) -> void:
	_add_pillar(pal, Vector3(-7.8, 0, -6.8), 4.6)
	_add_pillar(pal, Vector3(7.8, 0, -6.8), 4.6)
	_add_pillar(pal, Vector3(-15.2, 0, 2.2), 4.4)
	_add_pillar(pal, Vector3(15.2, 0, 2.2), 4.4)
	var fg_tint := Color(0.20, 0.24, 0.38)   # 近景压成偏冷剪影，像《哈迪斯》的前景暗柱
	_add_pillar(pal, Vector3(-13.8, 0, 5.4), 5.4, fg_tint)
	_add_pillar(pal, Vector3(13.8, 0, 5.4), 5.4, fg_tint)


# ================================================================ 各房型布景

## 战斗房 / 起点房：柱廊 + 两个火盆（中间留干净给战斗）
func _build_battle(pal: Dictionary) -> void:
	_add_colonnade(pal)
	_add_brazier(pal, Vector3(-5.0, 0, -5.6), 2.6)
	_add_brazier(pal, Vector3(5.0, 0, -5.6), 2.6)


## 宝箱房：柱廊 + 手绘宝箱立牌 + 两侧金火盆 + 金色地面光晕
func _build_treasure(pal: Dictionary) -> void:
	_add_colonnade(pal)
	var st: Dictionary = _add_stand(theme_id, "chest", Vector3(0.0, 0.0, -4.8), 2.6, Color.WHITE, "Chest")
	var chest: Node3D = st["node"]
	var w: float = st["width"]
	_add_shadow(chest, Vector3(0, 0, 0.25), Vector2(w * 1.25, w * 0.62))
	_add_box_collider(chest, Vector3(0.0, 0.65, 0.0), Vector3(w * 0.74, 1.3, 1.3))
	_occupied.append({"pos": Vector2(0.0, -4.8), "radius": w * 0.5 + 0.35})
	_add_pool(chest, Vector3(0, 0, 1.2), Vector2(w * 2.6, w * 1.35), pal["accent"], 0.24)
	_add_glow(chest, Vector3(0, 1.35, 0.18), Vector2(w * 1.05, w * 0.85), pal["accent"], 0.08)
	_add_brazier(pal, Vector3(-4.4, 0, -4.9), 2.4)
	_add_brazier(pal, Vector3(4.4, 0, -4.9), 2.4)


## 商店房：柱廊 + 手绘摊位立牌 + 两侧火盆 + 暖光；有北门时摊位右移让开
func _build_shop(pal: Dictionary) -> void:
	_add_colonnade(pal)
	var sx: float = 5.0 if has_north_door else 0.0
	var st: Dictionary = _add_stand(theme_id, "stall", Vector3(sx, 0.0, -4.4), 4.0, Color.WHITE, "Stall")
	var stall: Node3D = st["node"]
	var w: float = st["width"]
	_add_shadow(stall, Vector3(0, 0, 0.45), Vector2(w * 1.05, w * 0.42))
	_add_box_collider(stall, Vector3(0.0, 1.0, 0.0), Vector3(w * 0.86, 2.0, 1.45))
	_occupied.append({"pos": Vector2(sx, -4.4), "radius": w * 0.45 + 0.35})
	_add_pool(stall, Vector3(0, 0, 1.8), Vector2(w * 1.25, 4.0), pal["flame"], 0.13)
	_add_glow(stall, Vector3(0, 2.85, 0.25), Vector2(w * 0.55, 2.6), pal["flame"], 0.06)
	_add_brazier(pal, Vector3(sx - 4.8, 0, -4.8), 2.3)
	_add_brazier(pal, Vector3(sx + 4.8, 0, -4.8), 2.3)


## BOSS 房：柱廊 + 手绘巨门立牌 + 两个大号火盆 + 法阵地面光晕
func _build_boss(pal: Dictionary) -> void:
	_add_colonnade(pal)
	var st: Dictionary = _add_stand(theme_id, "gate", Vector3(0.0, 0.0, -3.6), 5.4, Color.WHITE, "BossGate")
	var gate: Node3D = st["node"]
	var w: float = st["width"]
	_add_shadow(gate, Vector3(0, 0, 0.6), Vector2(w * 1.55, w * 0.75))
	_add_box_collider(gate, Vector3(0.0, 0.6, 0.0), Vector3(w * 0.84, 1.2, 1.5))
	_occupied.append({"pos": Vector2(0.0, -3.6), "radius": w * 0.45 + 0.35})
	_add_pool(gate, Vector3(0, 0, 1.9), Vector2(11.0, 5.0), pal["glow"], 0.22)
	_add_glow(gate, Vector3(0, 2.75, 0.2), Vector2(w * 1.15, w * 1.15), pal["flame"], 0.07)
	_add_brazier(pal, Vector3(-5.4, 0, -4.0), 3.2, true)
	_add_brazier(pal, Vector3(5.4, 0, -4.0), 3.2, true)


# ================================================================ 动画：光晕呼吸

func _process(delta: float) -> void:
	if _pools.is_empty():
		return
	_t += delta
	for p in _pools:
		var mat: StandardMaterial3D = p["mat"]
		if mat == null:
			continue
		var c: Color = mat.albedo_color
		c.a = float(p["base"]) * (0.87 + 0.13 * sin(_t * 3.1 + float(p["phase"])))
		mat.albedo_color = c