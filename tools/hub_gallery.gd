extends SceneTree
## 局外营地 3D 实机截图与核对：5 大层各截一张到 %TEMP%/ember_hub/layer<1-5>_<theme>.png
## 用法（需要显示/虚拟显示）：godot --path . -s res://tools/hub_gallery.gd

const LAYERS := ["kingdom", "elf", "dwarf", "witch", "demon"]
const EXPECT_NPCS := [2, 1, 1, 1, 1]


func _initialize() -> void:
	_run.call_deferred()


func _shot(out_dir: String, file_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file_name + ".png"))
	print("HUB SHOT %s" % file_name)


func _count_meshes(n: Node) -> int:
	var c: int = 0
	if n is MeshInstance3D:
		c += 1
	for ch in n.get_children():
		c += _count_meshes(ch)
	return c


func _run() -> void:
	var SaveData = load("res://scripts/save_data.gd")
	SaveData.path = "user://hub_gallery_save.json"
	SaveData.delete_save()
	await process_frame
	var tmp_env: String = OS.get_environment("TEMP")
	var out_dir: String = tmp_env.path_join("ember_hub") if tmp_env != "" else ProjectSettings.globalize_path("user://ember_hub")
	DirAccess.make_dir_recursive_absolute(out_dir)
	SaveData.ensure_loaded()
	SaveData.cleared_layers = 4
	SaveData.gold = 235
	change_scene_to_file("res://scenes/hub.tscn")
	for i in 16:
		await process_frame
	var hub = current_scene
	var passed: int = 0
	for li in LAYERS.size():
		var layer: int = li + 1
		hub._set_layer(layer)
		for i in 12:
			await process_frame
		await _shot(out_dir, "layer%d_%s" % [layer, LAYERS[li]])
		var want_it: int = 2 + int(EXPECT_NPCS[li]) + (1 if li >= 1 and li <= 3 else 0)
		var meshes: int = _count_meshes(hub._art)
		var ok: bool = hub.current_layer == layer and hub._art != null and hub._art.theme_idx == li \
			and hub._interactables.size() == want_it and meshes >= 90
		if ok:
			passed += 1
		print("HUB CHECK layer%d %s interact=%d/%d meshes=%d %s" % [layer, LAYERS[li], hub._interactables.size(), want_it, meshes, "OK" if ok else "MISMATCH"])
	# 额外：第 1 层带铁匠对话的实机图
	hub._set_layer(1)
	for i in 6:
		await process_frame
	var npc_pos: Vector3 = Vector3(-5.3, 0.0, 2.6)
	hub._avatar.position = npc_pos
	hub._update_focus()
	hub._try_interact()
	for i in 6:
		await process_frame
	await _shot(out_dir, "layer1_dialog")
	# 额外：第 1 层传送石碑界面
	var HubData = load("res://scripts/hub_data.gd")
	hub._close_dialog()
	for i in 3:
		await process_frame
	hub._avatar.position = HubData.STONE_POS + Vector3(0.0, 0.0, 1.4)
	hub._update_focus()
	hub._try_interact()
	for i in 6:
		await process_frame
	await _shot(out_dir, "layer1_teleport")
	print("HUB GALLERY: %d/%d passed" % [passed, LAYERS.size()])
	SaveData.delete_save()
	quit()