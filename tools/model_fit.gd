extends SceneTree
## 怪物模型尺寸标定工具（替换 assets/models/enemies/*.glb 后跑一次）：
##   godot --path . -s res://tools/model_fit.gd
## 做法：用正交相机逐个渲染 glb（播放 Idle 姿态），扫描像素包围盒换算出真实世界尺寸（宽/高/上下左右边界），
## 写入 assets/models/enemies/model_fit.json。
## 游戏里 enemy.gd 读这份标定把模型缩放到该怪物设定的高度（sprite_height）并脚底贴地、左右居中。
## 注意：需要开窗口运行（不能 --headless）。

const MODEL_DIR := "res://assets/models/enemies/"
const FIT_PATH := "res://assets/models/enemies/model_fit.json"
const ORTHO_SIZE := 8.0   # 正交相机纵向可视高度（米）
const CAM_Y := 2.5        # 相机中心高度（米），纵向可见范围 = 2.5 ± 4.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var dir := DirAccess.open(MODEL_DIR)
	var names: Array = []
	for f in dir.get_files():
		if f.to_lower().ends_with(".glb"):
			names.append(f.get_basename())
	names.sort()
	var result: Dictionary = {}
	if FileAccess.file_exists(FIT_PATH):
		var old = JSON.parse_string(FileAccess.get_file_as_string(FIT_PATH))
		if old is Dictionary:
			result = old
	for n in names:
		var m := await _measure(String(n))
		if not m.is_empty():
			result[String(n)] = m
			print("FIT %s -> %s" % [n, str(m)])
		else:
			print("FIT %s 失败（没测到模型像素）" % n)
	var f := FileAccess.open(FIT_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(result, "  "))
	f.close()
	print("已写入 ", ProjectSettings.globalize_path(FIT_PATH))
	quit()


func _measure(n: String) -> Dictionary:
	var holder := Node3D.new()
	root.add_child(holder)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ORTHO_SIZE
	cam.position = Vector3(0, CAM_Y, 12)
	holder.add_child(cam)
	cam.look_at(Vector3(0, CAM_Y, 0), Vector3.UP)
	cam.make_current()

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 1.0
	env.environment = e
	holder.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.shadow_enabled = false
	holder.add_child(sun)

	var packed = load(MODEL_DIR + n + ".glb")
	if packed == null or not (packed is PackedScene):
		holder.queue_free()
		return {}
	var inst: Node3D = (packed as PackedScene).instantiate()
	holder.add_child(inst)
	var ap: AnimationPlayer = _find_ap(inst)
	if ap != null:
		for an in ap.get_animation_list():
			if String(an).to_lower().contains("idle"):
				ap.play(String(an))
				break

	await create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x := w
	var max_x := -1
	var min_y := h
	var max_y := -1
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c: Color = img.get_pixel(x, y)
			if maxf(maxf(c.r, c.g), c.b) > 0.06:
				if x < min_x: min_x = x
				if x > max_x: max_x = x
				if y < min_y: min_y = y
				if y > max_y: max_y = y
	holder.queue_free()
	await process_frame
	if max_x < 0:
		return {}
	var ppm: float = float(h) / ORTHO_SIZE
	var cx_px: float = (w - 1) * 0.5
	var cy_px: float = (h - 1) * 0.5
	var top_y: float = CAM_Y + (cy_px - float(min_y)) / ppm
	var bottom_y: float = CAM_Y + (cy_px - float(max_y)) / ppm
	var left_x: float = (float(min_x) - cx_px) / ppm
	var right_x: float = (float(max_x) - cx_px) / ppm
	return {
		"width": snappedf(right_x - left_x, 0.001),
		"height": snappedf(top_y - bottom_y, 0.001),
		"left": snappedf(left_x, 0.001),
		"right": snappedf(right_x, 0.001),
		"bottom": snappedf(bottom_y, 0.001),
		"top": snappedf(top_y, 0.001),
	}


func _find_ap(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null