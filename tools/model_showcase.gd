extends SceneTree
## 怪物图鉴展示脚本（5 大层 × 5 类怪物，全部由 scripts/monster_art.gd 程序化建模）：
##   godot --path . --resolution 1800x1350 -s res://tools/model_showcase.gd
## 需要开窗口运行（不能 --headless），输出 docs/screenshots/model_showcase.png。

const OUT_PATH := "res://docs/screenshots/model_showcase.png"
const XS := [-7.4, -3.7, 0.0, 3.7, 7.4]
const ZS := [12.6, 6.3, 0.0, -6.3, -12.6]
const NAMES := ["史莱姆", "蝠", "法师", "暴徒", "大BOSS"]
const THEME_TINTS := [Color(0.86, 0.90, 1.0), Color(0.80, 0.98, 0.82), Color(1.0, 0.89, 0.74), Color(0.90, 0.82, 1.0), Color(1.0, 0.78, 0.76)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.075, 0.085, 0.13)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.82, 0.86, 1.0)
	e.ambient_light_energy = 0.75
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54, 22, 0)
	sun.light_energy = 1.15
	world.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(44, 40)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.16, 0.17, 0.23)
	floor_mi.material_override = fm
	world.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.fov = 36.0
	cam.position = Vector3(0.0, 22.0, 30.0)
	world.add_child(cam)
	cam.look_at(Vector3(0, 0.8, 0.0), Vector3.UP)
	cam.make_current()

	var EnemyScene = load("res://scenes/enemy.tscn")
	for t in 5:
		for k in 5:
			var en = EnemyScene.instantiate()
			var floor_num: int = t * 3 + 2
			var opts: Dictionary = {"tint": THEME_TINTS[t]}
			if k == 4:
				opts["big_boss"] = true
				opts["name"] = "王国·堕落骑士" if t == 0 else NAMES[k]
			en.setup(k, floor_num, opts)
			en.position = Vector3(XS[k], 0, ZS[t])
			world.add_child(en)

	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var out: String = ProjectSettings.globalize_path(OUT_PATH)
	root.get_texture().get_image().save_png(out)
	print("SHOWCASE -> ", out)
	quit()
