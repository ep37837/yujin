extends SceneTree
## 临时：单独渲染 3D 房间布景（与 main 同机位/同光照），输出到工作区
const OUT_DIR := "C:/Users/ASDS/AppData/Local/Doubao/User Data/Default/.doubao/agent_mode/workspace/.sessions/38461848724049666/agents/m_0cwrfZuTrFS/room_prev/"
const RoomProps := preload("res://scripts/room_props.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.045, 0.075)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.56, 0.78)
	env.ambient_light_energy = 0.44
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -32.0, 0.0)
	sun.light_energy = 1.18
	sun.light_color = Color(1.0, 0.93, 0.84)
	sun.shadow_enabled = true
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 21.2, 13.24)
	cam.rotation_degrees = Vector3(-58.0, 0.0, 0.0)
	cam.fov = 46.0
	world.add_child(cam)
	cam.make_current()
	# 比例参考：2.35m 高的圆柱 + 敌人大小方块
	var ref := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.38
	cm.height = 2.35
	ref.mesh = cm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.9, 0.85, 0.7)
	ref.material_override = rm
	ref.position = Vector3(0.0, 1.175, 1.5)
	world.add_child(ref)

	var props := RoomProps.new()
	world.add_child(props)
	var cases := [["kingdom", "battle", true, ["N", "W", "E"]], ["kingdom", "treasure", false, ["S", "E"]], ["kingdom", "shop", true, ["N", "S", "W"]], ["kingdom", "boss", false, ["S"]]]
	for c in cases:
		props.apply(c[0], c[1], c[2], c[3])
		await create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p: String = OUT_DIR + "%s_%s.png" % [c[0], c[1]]
		img.save_png(p)
		print("ROOM -> ", p)
	quit()