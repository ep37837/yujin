extends SceneTree
## 怪物模型展示脚本（美术迭代时用来对比五个怪物的外观 / 大小 / 朝向）：
##   godot --path . -s res://tools/model_showcase.gd
## 把 slime / bat / mage / brute / boss(BigBoss) 并排摆出来，截图存到 docs/screenshots/model_showcase.png。
## 需要开窗口运行（不能 --headless）。

const OUT_PATH := "res://docs/screenshots/model_showcase.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.08, 0.1, 0.16)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.82, 1.0)
	e.ambient_light_energy = 0.8
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 28, 0)
	sun.light_energy = 1.2
	world.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 14)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.24, 0.27, 0.38)
	floor_mi.material_override = fm
	world.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.fov = 48.0
	cam.position = Vector3(0, 7.5, 11.5)
	world.add_child(cam)
	cam.look_at(Vector3(0, 1.6, 0), Vector3.UP)
	cam.make_current()

	var EnemyScene = load("res://scenes/enemy.tscn")
	var xs = [-5.4, -2.7, 0.0, 2.7, 5.4]
	for i in 5:
		var en = EnemyScene.instantiate()
		var opts: Dictionary = {"tint": Color(1, 1, 1)}
		if i == 4:
			opts = {"big_boss": true, "name": "BOSS", "tint": Color(1, 1, 1)}
		en.setup(i, 1, opts)
		en.position = Vector3(xs[i], 0, 0)
		world.add_child(en)

	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	var out: String = ProjectSettings.globalize_path(OUT_PATH)
	root.get_texture().get_image().save_png(out)
	print("SHOWCASE -> ", out)
	quit()