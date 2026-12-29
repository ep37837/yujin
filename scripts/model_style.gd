class_name ModelStyle
extends RefCounted
## 把导入的 glb 模型统一成「手绘墨线 + 两阶赛璐璐」风格的工具集。
## 所有场景件 / 角色配件都走这里，保证贴图、底色、描边强度一致。

const TOON_SHADER := preload("res://assets/shaders/toon_ink.gdshader")


## 新建一个统一手绘材质。base = 底色乘数，tint = 主题/氛围染色。
static func make_toon(tex: Texture2D, base: Color = Color.WHITE, tint: Color = Color.WHITE, opts: Dictionary = {}) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = TOON_SHADER
	sm.set_shader_parameter("base_color", base)
	sm.set_shader_parameter("tint", tint)
	sm.set_shader_parameter("state_color", Color.WHITE)
	sm.set_shader_parameter("glow", 0.0)
	sm.set_shader_parameter("ink", float(opts.get("ink", 0.82)))
	sm.set_shader_parameter("ink_width", float(opts.get("ink_width", 1.7)))
	sm.set_shader_parameter("shade_floor", float(opts.get("shade_floor", 0.68)))
	sm.set_shader_parameter("shade_tint", opts.get("shade_tint", Color(0.68, 0.72, 0.90)))
	if tex != null:
		sm.set_shader_parameter("use_texture", true)
		sm.set_shader_parameter("albedo_tex", tex)
	else:
		sm.set_shader_parameter("use_texture", false)
	return sm


## 取某个 MeshInstance3D 的原材质信息（底色 + 贴图），已经是自定义 ShaderMaterial 时返回空。
static func _source_info(mi: MeshInstance3D, surface: int) -> Dictionary:
	var src = mi.get_active_material(surface)
	if src is BaseMaterial3D:
		var bm := src as BaseMaterial3D
		return {"color": bm.albedo_color, "tex": bm.albedo_texture}
	return {}


## 给一个模型实例的所有表面套上统一手绘材质（保留原底色/贴图），返回创建的材质列表。
static func style_tree(node: Node, tint: Color = Color.WHITE, opts: Dictionary = {}) -> Array:
	var mats: Array = []
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				if mi.get_surface_override_material(s) is ShaderMaterial:
					mats.append(mi.get_surface_override_material(s))
					continue
				var info := _source_info(mi, s)
				if info.is_empty():
					continue
				var sm := make_toon(info["tex"], info["color"], tint, opts)
				mi.set_surface_override_material(s, sm)
				mats.append(sm)
	for c in node.get_children():
		mats.append_array(style_tree(c, tint, opts))
	return mats