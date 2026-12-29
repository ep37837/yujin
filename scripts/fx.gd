extends RefCounted
## 通用打击反馈 / 特效工具（静态函数）：
## 伤害飘字（Label3D）、范围圆环提示（ring.png 贴地）、挥砍弧光（slash.png）、屏幕震动。
## 所有临时节点都挂在主场景的 FX 节点下，由 main.gd 的 shake_camera() 处理镜头震动。

const RING_TEX := preload("res://assets/sprites/ring.png")
const SLASH_TEX := preload("res://assets/sprites/slash.png")

static var _font_cache: SystemFont = null


static func _font() -> SystemFont:
	if _font_cache == null:
		_font_cache = SystemFont.new()
		_font_cache.font_names = PackedStringArray([
			"Microsoft YaHei UI", "Microsoft YaHei", "SimHei",
			"Noto Sans CJK SC", "Droid Sans Fallback", "sans-serif",
		])
	return _font_cache


## 供其他脚本（BOSS 名牌、门牌等 Label3D）共用的中文字体
static func label_font() -> SystemFont:
	return _font()


static func _fx_root(any: Node) -> Node:
	if any == null or not any.is_inside_tree():
		return null
	var scene := any.get_tree().current_scene
	if scene == null:
		return null
	return scene.get_node_or_null("FX")


## 伤害飘字：在角色头顶冒出一个会向上飘并淡出的文字
static func popup(any: Node, pos: Vector3, text: String, color: Color = Color.WHITE, font_size: int = 56) -> void:
	var root := _fx_root(any)
	if root == null:
		return
	var l := Label3D.new()
	l.text = text
	l.font = _font()
	l.font_size = font_size
	l.pixel_size = 0.008
	l.outline_size = 16
	l.outline_modulate = Color(0, 0, 0, 0.9)
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos + Vector3(randf_range(-0.25, 0.25), 1.35, 0)
	root.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 1.0, 0.65).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


## 地面圆环（用于技能范围、敌人蓄力落点、格挡火花）：从 start_ratio 扩散到 1 倍半径并淡出
static func ring_burst(any: Node, pos: Vector3, radius: float, color: Color, duration: float = 0.4, start_ratio: float = 0.35) -> void:
	var root := _fx_root(any)
	if root == null:
		return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	mi.mesh = q
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = RING_TEX
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	mi.position = Vector3(pos.x, 0.05, pos.z)
	mi.scale = Vector3(radius * start_ratio, radius * start_ratio, 1.0)
	root.add_child(mi)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, radius, 1.0), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mi, "transparency", 1.0, duration * 0.5).set_delay(duration * 0.5)
	tw.chain().tween_callback(mi.queue_free)


## 挥砍弧光（纯视觉，不参与判定）：用于敌人攻击、大招剑阵等
static func slash_fx(any: Node, pos: Vector3, color: Color, scale_f: float = 1.0, duration: float = 0.22) -> void:
	var root := _fx_root(any)
	if root == null:
		return
	var sp := Sprite3D.new()
	sp.texture = SLASH_TEX
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.transparent = true
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.pixel_size = 0.03 * scale_f
	sp.modulate = color
	sp.position = Vector3(pos.x, 0.95, pos.z)
	root.add_child(sp)
	var tw := sp.create_tween()
	tw.set_parallel(true)
	tw.tween_property(sp, "modulate:a", 0.0, duration)
	tw.tween_property(sp, "scale", Vector3(1.15, 1.15, 1.15), duration)
	tw.chain().tween_callback(sp.queue_free)


## 镜头震动：转交给 main.gd
static func shake(any: Node, amount: float) -> void:
	if any == null or not any.is_inside_tree():
		return
	var scene := any.get_tree().current_scene
	if scene != null and scene.has_method("shake_camera"):
		scene.shake_camera(amount)