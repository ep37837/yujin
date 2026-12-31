extends SceneTree
## 临时接入验收：直接走游戏内 HeroModel.build()，验证 v1.1 GLB、65 骨和外部动画轨道。

const OUT := "D:/my game/余烬/建模素材/主角建模v1.1/godot_candidate"
var hero: HeroModel
var cam: Camera3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(900, 1200)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.055, 0.06, 0.075)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.80, 0.88)
	e.ambient_light_energy = 0.75
	env.environment = e
	root.add_child(env)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -25, 0)
	key.light_energy = 1.5
	root.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 130, 0)
	fill.light_energy = 0.55
	root.add_child(fill)

	cam = Camera3D.new()
	cam.fov = 40
	cam.near = 0.03
	cam.far = 100
	cam.position = Vector3(0.0, 1.35, 4.4)
	root.add_child(cam)
	cam.look_at(Vector3(0.0, 1.18, 0.0), Vector3.UP)
	cam.make_current()

	hero = HeroModel.new()
	root.add_child(hero)
	hero.build({"height": 2.35})
	hero.position = Vector3.ZERO
	await process_frame
	await process_frame

	print("[STAGE19] use_v11=", hero.use_v11)
	print("[STAGE19] scale=", hero.model_scale)
	print("[STAGE19] skeleton=", hero.skeleton != null, " bones=", hero.skeleton.get_bone_count() if hero.skeleton else -1)
	print("[STAGE19] anim_path=", hero._skeleton_anim_path)
	print("[STAGE19] current=", hero.ap.current_animation, " has_walk=", hero.ap.has_animation("Walk"), " has_jog=", hero.ap.has_animation("Jog_Fwd"))
	print("[STAGE19] mats=", hero.mats.size(), " children=", hero.get_child_count())

	var anim := "Walk"
	if not hero.ap.has_animation(anim):
		anim = "Jog_Fwd"
	if not hero.ap.has_animation(anim):
		anim = "Idle"
	hero.ap.play(anim)
	hero.ap.pause()
	for spec in [["front_080", 0.08, Vector3(0.0, 1.35, 4.4)], ["front_320", 0.32, Vector3(0.0, 1.35, 4.4)], ["side_320", 0.32, Vector3(4.4, 1.35, 0.05)]]:
		var tag: String = spec[0]
		var t: float = spec[1]
		cam.position = spec[2]
		cam.look_at(Vector3(0.0, 1.18, 0.0), Vector3.UP)
		hero.ap.seek(t, true)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := OUT + "/game_integration_z090d_%s.png" % tag
		print("[STAGE19] save ", path, " err=", img.save_png(path))

	hero.ap.play("Idle")
	hero.ap.pause()
	hero.ap.seek(0.2, true)
	cam.position = Vector3(0.0, 1.35, 4.4)
	cam.look_at(Vector3(0.0, 1.18, 0.0), Vector3.UP)
	await process_frame
	await RenderingServer.frame_post_draw
	var idle_path := OUT + "/game_integration_z090d_idle.png"
	print("[STAGE19] save ", idle_path, " err=", root.get_texture().get_image().save_png(idle_path))
	quit(0)
